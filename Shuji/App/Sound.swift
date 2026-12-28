import AVFoundation
import UIKit

/// 原型用 WebAudio 現場合成兩個音；現在是 pop（啵：記好一節、拔出地瓜）和 ping（輕鈴：回來開花）。
/// 這裡照同樣的參數先算成 PCM 緩衝，用 AVAudioEngine 播。
/// 用 ambient 類別：靜音鍵切掉就不出聲，也不會打斷正在播的音樂。
///
/// 引擎、session、緩衝全部只在 `queue` 這條序列佇列上碰，主執行緒只負責丟工作過去，
/// 所以第一次開機（setCategory、setActive、engine.start）不會卡住按下去那一格（效能審查 2026-11-26 第 1 列）。
final class SoundPlayer {
    static let shared = SoundPlayer()

    /// 最後一次播完多久把引擎暫停，省電
    private static let idleDelay: TimeInterval = 3

    private let queue = DispatchQueue(label: "shuji.sound", qos: .userInitiated)
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    /// 風鈴的尾巴長，自己一條，落地的聲音才不會切掉它
    private let chimePlayer = AVAudioPlayerNode()
    private let sampleRate: Double = 44_100
    private let format: AVAudioFormat
    // 以下都只在 queue 上讀寫
    private var wired = false
    private var sessionReady = false
    private var popBuffer: AVAudioPCMBuffer?
    private var pingBuffer: AVAudioPCMBuffer?
    private var boingBuffer: AVAudioPCMBuffer?
    private var plopBuffer: AVAudioPCMBuffer?
    /// 捏、放開的錄音（Shuji/Sounds，從捏捏史萊姆搬來）：各三段輪流播。第一次捏才讀
    private var squeezeClips: [AVAudioPCMBuffer]?
    private var unsqueezeClips: [AVAudioPCMBuffer]?
    /// 拎起來啵一聲、落地（同一批錄音，各四段）。第一次拎才讀
    private var unstickClips: [AVAudioPCMBuffer]?
    private var landClips: [AVAudioPCMBuffer]?
    /// 拉長的那一聲、黏在牆上（同一批錄音，各四段，2026-12-27 接物理時搬來）。第一次用到才讀
    private var stretchClips: [AVAudioPCMBuffer]?
    private var clingClips: [AVAudioPCMBuffer]?
    private var turn = 0
    /// 拉絲、搓揉兩條循環音（2026-12-28，照捏捏史萊姆 SlimeAudio 的 pullVoice、rubVoice）：音量、音高、亮度每一格跟著物理走
    private final class LoopVoice {
        let player = AVAudioPlayerNode()
        let speed = AVAudioUnitVarispeed()
        let eq = AVAudioUnitEQ(numberOfBands: 1)
        var level: Double = 0
        var playing: Bool = false
        var takes: [AVAudioPCMBuffer]? = nil
        init() {
            let b = eq.bands[0]
            b.filterType = .lowPass
            b.frequency = 8000
            b.bandwidth = 0.7
            b.bypass = false
        }
    }
    private let pullLoop = LoopVoice()
    private let rubLoop = LoopVoice()
    /// 拉多長（幾個半徑）、拉長得多快（抹平 60 毫秒）、上次幫引擎延命是幾時
    private var loopStretch: Double = 0
    private var loopSpeed: Double = 0
    private var loopKeptAt: CFTimeInterval = 0
    /// 只在主執行緒碰：放手之後還要再算多久（等聲音收完），到 0 就不再丟工作
    private var loopTail: Double = 0
    private var idle: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []

    private struct Pluck {
        var freq: Double
        var dur: Double
        var triangle: Bool
        var vol: Double
        var delay: Double = 0
        /// 從目標頻率的幾倍滑過來、滑多久。大於 1 往下掉（咚），小於 1 往上揚（啵）
        var slide: Double = 1.6
        var slideTime: Double = 0.03
    }

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
            ?? AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)!
        // 接線和算兩個音都丟到背景，init 本身不做重活
        queue.async { [weak self] in
            self?.wire()
            self?.renderBuffers()
        }

        let center = NotificationCenter.default
        // 進背景就停，不要掛著音訊硬體
        observers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification,
                                            object: nil, queue: nil) { [weak self] _ in
            self?.queue.async { self?.halt() }
        })
        // 被電話、鬧鐘打斷：系統會把引擎停掉、session 也可能被關，下次播時重新開
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification,
                                            object: nil, queue: nil) { [weak self] _ in
            self?.queue.async { self?.sessionReady = false }
        })
    }

    /// 「今天」頁出現時先叫：在背景把 session 和引擎開起來，按下去就不用等
    func warmUp() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.start() { self.scheduleIdle() }
        }
    }

    /// 按下去那一刻先把引擎叫醒，按滿時播放就不會慢半拍
    func prime() { warmUp() }

    /// 啵
    func pop() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.popBuffer == nil { self.renderBuffers() }
            self.play(self.popBuffer)
        }
    }

    func ping() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.pingBuffer == nil { self.renderBuffers() }
            self.play(self.pingBuffer)
        }
    }

    /// 彈出窗外：往上揚的一聲。前面捏的聲音還沒播完就切掉，才跟得上手
    func boing() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.boingBuffer == nil { self.renderBuffers() }
            self.play(self.boingBuffer, now: true)
        }
    }

    /// 飛的時候撞到風鈴
    func chime() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.pingBuffer == nil { self.renderBuffers() }
            guard let buffer = self.pingBuffer, self.start() else { return }
            if !self.chimePlayer.isPlaying { self.chimePlayer.play() }
            self.chimePlayer.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
            self.scheduleIdle()
        }
    }

    /// 落地：短短一聲往下掉
    func plop() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.plopBuffer == nil { self.renderBuffers() }
            self.play(self.plopBuffer, now: true)
        }
    }

    /// 捏下去：濕濕軟軟的一聲
    func squeeze() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.squeezeClips == nil { self.squeezeClips = self.clips("ai-press-wet") }
            self.turn += 1
            self.playOne(self.squeezeClips)
        }
    }

    /// 放開
    func unsqueeze() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.unsqueezeClips == nil { self.unsqueezeClips = self.clips("ai-release-wet") }
            self.playOne(self.unsqueezeClips)
        }
    }

    /// 從窗台被拎起來：啵。前面捏的聲音切掉，才跟得上手
    func unstick() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.unstickClips == nil { self.unstickClips = self.clips("ai-fx-unstick", count: 4) }
            self.turn += 1
            self.playOne(self.unstickClips, now: true)
        }
    }

    /// 掉回窗台
    func land() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.landClips == nil { self.landClips = self.clips("ai-fx-land", count: 4) }
            self.turn += 1
            self.playOne(self.landClips, now: true)
        }
    }

    /// 被拉長：短短黏黏的一聲。不切掉前面的，連著拉的時候才接得起來
    func stretch() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.stretchClips == nil { self.stretchClips = self.clips("ai-pull-strand", count: 4) }
            self.turn += 1
            self.playOne(self.stretchClips)
        }
    }

    /// 黏到牆上
    func cling() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.clingClips == nil { self.clingClips = self.clips("ai-fx-cling", count: 4) }
            self.turn += 1
            self.playOne(self.clingClips, now: true)
        }
    }

    // MARK: 拉絲、搓揉循環音（窗台那隻接物理，Rig/SlimeRigHost.swift 每一格叫一次，主執行緒）

    /// rub 搓得多用力（0 到 1，已經乘過 rubMax）、stretch 拉多長（幾個半徑）、open 手指多快拉開新的地方（每秒幾個半徑）、
    /// grabbing 有沒有抓著、share 兩條循環音打幾折（有顆粒聲時 0.5）。數字照捏捏史萊姆 SlimeAudio.frame
    func rigLoops(dt: Double, rub: Double, stretch: Double, open: Double, grabbing: Bool,
                  pullMax: Double, rubMax: Double, share: Double) {
        if grabbing || rub > 0.005 {
            loopTail = 0.6
        } else if loopTail > 0 {
            loopTail -= dt
        } else {
            return
        }
        queue.async { [weak self] in
            self?.driveLoops(dt: dt, rub: rub, stretch: stretch, open: open, grabbing: grabbing,
                             pullMax: pullMax, rubMax: rubMax, share: share)
        }
    }

    /// 物理那一層收掉：兩條循環音馬上停
    func rigLoopsStop() {
        loopTail = 0
        queue.async { [weak self] in self?.stopLoops() }
    }

    // MARK: 以下只在 queue 上跑

    private static func clamp(_ x: Double, _ a: Double, _ b: Double) -> Double { max(a, min(b, x)) }

    private func driveLoops(dt rawDt: Double, rub: Double, stretch rawStretch: Double, open rawOpen: Double, grabbing: Bool,
                            pullMax: Double, rubMax: Double, share: Double) {
        let dt: Double = SoundPlayer.clamp(rawDt, 0.001, 0.1)
        let stretch: Double = grabbing ? rawStretch : 0
        let vraw: Double = abs(stretch - loopStretch) / dt
        loopStretch = stretch
        loopSpeed += (vraw - loopSpeed) * (1 - exp(-dt / 0.06))
        let st: Double = stretch
        let v: Double = loopSpeed
        // 拉絲：越細越高越亮、越快越大聲、撐著不動幾乎沒聲音；手指拉開新的地方有一層底
        let pullOn: Double = 0.2
        let open: Double = grabbing ? max(0, rawOpen) : 0
        let base: Double = open > 0 ? pullMax * PullFxSet.g * min(1, open / PullFxSet.v) : 0
        let pulling: Bool = grabbing && (stretch > pullOn || base > 0.005)
        let gain: Double = (0.12 + 0.18 * (1 - exp(-max(0, st - 0.6) / 4))) * SoundPlayer.clamp((st - 0.2) / 0.4, 0, 1) + 0.88 * min(1, v / 2.5)
        let loud: Double = stretch > pullOn ? pullMax * SoundPlayer.clamp(gain, 0, 1) : 0
        let pullTarget: Double = (pulling ? max(loud, base) : 0) * share
        let pullRate: Double = 0.85 * pow(2, 16 * (1 - exp(-st / 5)) / 12)
        let pullLowpass: Double = 1000 + 7000 * (1 - exp(-st / 5))
        drive(pullLoop, name: "ai-pull-loop", target: pullTarget, dt: dt, attack: 0.05, decay: 0.12,
              rate: pulling ? pullRate : nil, lowpass: pulling ? pullLowpass : nil)
        // 搓揉：拉遠了就讓給拉絲那一條
        let duck: Double = SoundPlayer.clamp(1 - (st - 0.3) / 0.7, 0, 1)
        let level: Double = SoundPlayer.clamp(rub, 0, 1) * duck * share
        let n: Double = rubMax > 0 && share > 0 ? SoundPlayer.clamp(level / share / rubMax, 0, 1) : 0
        drive(rubLoop, name: "ai-rub-loop61", target: level, dt: dt, attack: 0.06, decay: 0.06,
              rate: 0.94 + 0.12 * n, lowpass: 1400 + 2600 * n)
        // 還在響就不要讓引擎被暫停（一秒延一次就夠）
        if pullLoop.playing || rubLoop.playing {
            let now: CFTimeInterval = CACurrentMediaTime()
            if now - loopKeptAt > 1 {
                loopKeptAt = now
                scheduleIdle()
            }
        }
    }

    private func drive(_ v: LoopVoice, name: String, target: Double, dt: Double, attack: Double, decay: Double,
                       rate: Double?, lowpass: Double?) {
        // 引擎被系統停掉了（來電、進背景）：當成沒在播，下次要響再重開
        if v.playing && !engine.isRunning {
            v.playing = false
            v.level = 0
        }
        if target > 0.005 && !v.playing {
            if v.takes == nil { v.takes = clips(name, count: 4) }
            guard let takes = v.takes, !takes.isEmpty, start() else { return }
            v.player.stop()
            v.player.volume = 0
            v.level = 0
            v.player.scheduleBuffer(takes[Int.random(in: 0..<takes.count)], at: nil, options: .loops, completionHandler: nil)
            v.player.play()
            v.playing = true
            loopKeptAt = CACurrentMediaTime()
            scheduleIdle()
        }
        guard v.playing else { return }
        v.level += (target - v.level) * (1 - exp(-dt / (target > v.level ? attack : decay)))
        v.player.volume = Float(v.level)
        if let rate { v.speed.rate += (Float(rate) - v.speed.rate) * Float(1 - exp(-dt / 0.03)) }
        if let lowpass { v.eq.bands[0].frequency += (Float(lowpass) - v.eq.bands[0].frequency) * Float(1 - exp(-dt / 0.03)) }
        if target <= 0.005 && v.level < 0.004 {
            v.player.stop()
            v.playing = false
            v.level = 0
        }
    }

    private func stopLoops() {
        for v in [pullLoop, rubLoop] where v.playing {
            v.player.stop()
            v.playing = false
            v.level = 0
        }
        loopStretch = 0
        loopSpeed = 0
    }

    private func attach(_ v: LoopVoice) {
        engine.attach(v.player)
        engine.attach(v.speed)
        engine.attach(v.eq)
        engine.connect(v.player, to: v.speed, format: format)
        engine.connect(v.speed, to: v.eq, format: format)
        engine.connect(v.eq, to: engine.mainMixerNode, format: format)
    }

    private func playOne(_ clips: [AVAudioPCMBuffer]?, now: Bool = false) {
        guard let clips, !clips.isEmpty else { return }
        play(clips[turn % clips.count], now: now)
    }

    /// 讀 <name>-01 到 0<count>。檔都是 44.1k 單聲道；格式對不上的跳過，接上去會當掉
    private func clips(_ name: String, count: Int = 3) -> [AVAudioPCMBuffer] {
        (1...max(1, count)).compactMap { i -> AVAudioPCMBuffer? in
            guard let url = Bundle.main.url(forResource: "\(name)-0\(i)", withExtension: "wav"),
                  let file = try? AVAudioFile(forReading: url),
                  file.processingFormat.sampleRate == format.sampleRate,
                  file.processingFormat.channelCount == format.channelCount,
                  let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
            else { return nil }
            do { try file.read(into: buffer) } catch { return nil }
            return buffer
        }
    }

    private func wire() {
        guard !wired else { return }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.attach(chimePlayer)
        engine.connect(chimePlayer, to: engine.mainMixerNode, format: format)
        attach(pullLoop)
        attach(rubLoop)
        wired = true
    }

    private func renderBuffers() {
        if popBuffer == nil {
            popBuffer = render([
                // 底下一點點悶的「咚」撐住，上面是往上揚的「啵」
                Pluck(freq: 150, dur: 0.16, triangle: true, vol: 0.28),
                Pluck(freq: 620, dur: 0.13, triangle: false, vol: 0.42, delay: 0.01, slide: 0.42, slideTime: 0.055),
            ])
        }
        if pingBuffer == nil {
            pingBuffer = render([
                // 輕鈴：不滑音，尾巴長一點，泛音照鈴鐺的比例（2.76 倍）很快就淡
                Pluck(freq: 1175, dur: 1.1, triangle: false, vol: 0.12, slide: 1),
                Pluck(freq: 1760, dur: 0.8, triangle: false, vol: 0.05, delay: 0.09, slide: 1),
                Pluck(freq: 3243, dur: 0.35, triangle: false, vol: 0.03, slide: 1),
            ])
        }
        if boingBuffer == nil {
            boingBuffer = render([Pluck(freq: 820, dur: 0.24, triangle: false, vol: 0.2, slide: 0.3, slideTime: 0.22)])
        }
        if plopBuffer == nil {
            plopBuffer = render([Pluck(freq: 130, dur: 0.14, triangle: false, vol: 0.3, slide: 3.2, slideTime: 0.12)])
        }
    }

    private func start() -> Bool {
        wire()
        if engine.isRunning { return true }
        do {
            if !sessionReady {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.ambient, options: [.mixWithOthers])
                try session.setActive(true)
                sessionReady = true
            }
            try engine.start()
            return true
        } catch {
            sessionReady = false
            return false
        }
    }

    private func play(_ buffer: AVAudioPCMBuffer?, now: Bool = false) {
        guard let buffer, start() else { return }
        if !player.isPlaying { player.play() }
        player.scheduleBuffer(buffer, at: nil, options: now ? .interrupts : [], completionHandler: nil)
        scheduleIdle()
    }

    /// 最後一次叫醒或播放之後 3 秒沒事就暫停引擎；再播時 start() 會自己接上
    private func scheduleIdle() {
        idle?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.engine.isRunning else { return }
            self.engine.pause()
        }
        idle = item
        queue.asyncAfter(deadline: .now() + SoundPlayer.idleDelay, execute: item)
    }

    /// 進背景：整個停掉，回來第一次播再開
    private func halt() {
        idle?.cancel()
        idle = nil
        guard wired else { return }
        if player.isPlaying { player.stop() }
        if chimePlayer.isPlaying { chimePlayer.stop() }
        stopLoops()
        if engine.isRunning { engine.stop() }
    }

    private func render(_ plucks: [Pluck]) -> AVAudioPCMBuffer? {
        let total = (plucks.map { $0.delay + $0.dur }.max() ?? 0) + 0.05
        let frames = AVAudioFrameCount(total * sampleRate)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        let count = Int(frames)
        for i in 0..<count { data[i] = 0 }

        for p in plucks {
            var phase = 0.0
            var lowpass = 0.0
            let alpha = 1 - exp(-2 * Double.pi * (p.freq * 6) / sampleRate)
            let startFrame = Int(p.delay * sampleRate)
            let n = Int(p.dur * sampleRate)
            for j in 0..<n {
                let tt = Double(j) / sampleRate
                // 頻率從 slide 倍指數滑到目標，slideTime 內
                let f = tt < p.slideTime ? p.freq * pow(p.slide, 1 - tt / p.slideTime) : p.freq
                phase += 2 * Double.pi * f / sampleRate
                let s = sin(phase)
                let wave = p.triangle ? (2 / Double.pi) * asin(s) : s
                // 音量 5 毫秒內拉到 vol，再指數衰減到 0.0001
                let env: Double
                if tt < 0.005 {
                    env = p.vol * tt / 0.005
                } else {
                    env = p.vol * pow(0.0001 / p.vol, (tt - 0.005) / max(0.001, p.dur - 0.005))
                }
                lowpass += alpha * (wave * env - lowpass)
                let idx = startFrame + j
                if idx < count { data[idx] += Float(lowpass) }
            }
        }
        for i in 0..<count { data[i] = max(-1, min(1, data[i])) }
        return buf
    }
}
