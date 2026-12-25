import Foundation
import Observation
#if canImport(UIKit)
import UIKit
#endif

/// 設定頁裡要被「卡住了」那幾列捲到的欄位
enum SettingsTarget: Hashable {
    case trigger
    case floor
    case backup
    case why
    case rival
    case block
    case reward
    case travelFloor
}

/// 從三個分頁推進去的第二層
enum Route: Hashable {
    case sentence
    case basket
    case family
    case skipReasons
    case ai
    /// 成就（2026-12-10）
    case achievements
    /// 支援對話的「我的回報」清單（2026-12-20）
    case support
    /// 史萊姆的苗圃、家譜（2026-12-21）
    case nursery
    case slimeFamily
    /// 全部的明信片（2026-12-23）
    case postcards
    /// 畢業的史萊姆住的農場（2026-12-22）
    case farm
    /// 窗外風景：自己挑一扇（2026-12-23）
    case homeView
    /// 設定（2026-12-22 三頁重排：設定不再是一頁，從農場、紀錄右上角的齒輪推進來）
    case settings
}

/// 整個 app 唯一的狀態容器。動作都在這裡，畫面只負責畫。
/// 存檔是 Application Support/Shuji/state.json（v2，.analytics/04-資料結構.md）。
/// 每個動作都是「加一筆紀錄」：撤銷是標記，挖地瓜不清紀錄，改開關句留一筆改版。
@MainActor
@Observable
final class Store {
    var state: AppState
    /// 0 農場、1 今天、2 紀錄（2026-12-22 三頁重排；設定改成 Route.settings）。沒有存檔，每次打開都停在今天
    var page: Int = 1 {
        didSet { if page != oldValue { route = [] } }
    }
    /// 推進去的頁。換分頁就清掉
    var route: [Route] = []
    /// 提示條那一句（過去式短句）。左邊的圖示、右邊的文字鈕在下面兩欄（03 第 1 項改法 1）
    var toast: String? = nil
    /// 提示條左邊的 SF Symbol，交代剛做了什麼；nil 不放
    private(set) var toastIcon: String? = nil
    /// 提示條右邊那顆文字鈕的字（復原、還原、打開設定）；nil 沒有按鈕
    private(set) var toastAction: String? = nil
    /// 每出一次提示條加一（換一條時的動畫、讀屏念都看這個）
    private(set) var toastSerial = 0
    @ObservationIgnored private var toastPerform: (() -> Void)? = nil
    /// 讀屏開著：提示條念出來、不自動收（測試換掉）
    @ObservationIgnored var screenReaderOn: @MainActor () -> Bool = { Store.voiceOverRunning() }
    /// 剛記了一節，下次畫藤要播長出來的動畫
    var vineGrow = false
    /// 正在跑的那個 Store（給 App Intent 用，讓捷徑記的那一節畫面馬上看得到）
    static weak var live: Store?
    var settingsTarget: SettingsTarget? = nil
    /// 從這週的田過去改設定時，下一次存下去的改版記成「從這週的田」
    var pendingVia: HabitChange.Via? = nil
    private(set) var tick = 0
    /// 上次 refreshToday 算到的那天；沒換日就不加 tick，畫面不用每分鐘全部重算（效能審查 2026-11-26）
    @ObservationIgnored private var lastDay: DayKey? = nil

    let now: () -> Date
    let timeZone: () -> TimeZone
    private let fileURL: URL?
    /// 自動備份檔放哪（挖地瓜、還原之前會寫一份）。預設是 Documents，檔案 app 看得到。
    private let backupDir: URL?
    /// 成就本（蔬菜家族共用元件，Achievements/VeggieAchievements.swift）。測試沒有存檔位置，只放記憶體
    let achievements: VeggieAchievementBook
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored var onSaved: ((AppState, DayKey) -> Void)?
    /// 編號產生器（測試時換成固定的）
    @ObservationIgnored var makeID: (String) -> String = { "\($0)-\(UUID().uuidString)" }

    init(now: @escaping () -> Date = Date.init,
         timeZone: @escaping () -> TimeZone = { TimeZone.current },
         fileURL: URL? = Store.defaultFileURL(),
         backupDir: URL? = Store.defaultBackupDir()) {
        self.now = now
        self.timeZone = timeZone
        self.fileURL = fileURL
        self.backupDir = backupDir
        self.achievements = VeggieAchievementBook(app: "shuji", all: ShujiAchievements.all,
                                                  defaults: fileURL == nil ? nil : .standard)
        self.state = Store.load(from: fileURL)
        self.state.migrateFields()
        #if !DEBUG
        self.state.dayOffset = 0
        #endif
        endTravel()
        // 舊存檔還沒有史萊姆的補上，有補才存
        if state.ensureSlimes() { save() }
        syncAchievements()
    }

    /// 存檔後對一次成就：新達成的記下來、跳提示（第一次對只記不跳）
    func syncAchievements() {
        achievements.sync(earned: ShujiAchievements.earned(state, today: today), now: now())
    }

    /// 旅行中這個狀態拿掉了（2026-11-25，改成跳過一次）：還停在旅行中的舊資料補一筆結束
    private func endTravel() {
        guard state.travel else { return }
        addMark(.travelOff, habit: nil)
        save()
    }

    // MARK: 今天

    var today: DayKey {
        _ = tick
        return computeToday()
    }

    /// 曆法照手機（跟 v1 一樣），時區可以換（測試、換時區）
    private func computeToday() -> DayKey {
        var cal = Calendar.current
        cal.timeZone = timeZone()
        return DayKey.today(now: now(), offset: state.dayOffset, calendar: cal)
    }

    /// 回到前景、或過了凌晨四點時叫一下。真的換日了才讓畫面重算「今天」
    func refreshToday() {
        let d = computeToday()
        guard d != lastDay else { return }
        lastDay = d
        tick &+= 1
    }

    /// 這一刻的世界標準時間與時區
    private func stamp() -> (at: String, tz: String) {
        (Stamp.string(now()), timeZone().identifier)
    }

    // MARK: 存檔

    nonisolated static func defaultFileURL() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("Shuji", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("state.json")
    }

    nonisolated static func defaultBackupDir() -> URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    }

    /// 寫一份備份檔：習慣史萊姆備份-<tag>-<日期>.json。回傳寫到哪，失敗回 nil。
    @discardableResult
    func writeBackup(tag: String) -> URL? {
        guard let dir = backupDir, let data = try? JSONEncoder().encode(state) else { return nil }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("習慣史萊姆備份-\(tag)-\(today.string).json")
        guard (try? data.write(to: url, options: .atomic)) != nil else { return nil }
        return url
    }

    /// 存檔只在這條序列佇列寫：先存的先寫完，主執行緒不等編碼與寫檔
    nonisolated private static let writer = DispatchQueue(label: "shuji.save", qos: .utility)

    /// 等還在排隊的存檔都寫完（進背景、讀檔之前叫）
    nonisolated static func flush() { writer.sync {} }

    nonisolated private static func load(from url: URL?) -> AppState {
        flush()
        guard let url, let data = try? Data(contentsOf: url) else { return AppState() }
        // 第一次用 v2 打開 v1 的存檔：轉換之前，原檔先原封不動留一份 state.v1.json
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any], obj["records"] == nil {
            let keep = url.deletingLastPathComponent().appendingPathComponent("state.v1.json")
            if !FileManager.default.fileExists(atPath: keep.path) { try? data.write(to: keep, options: .atomic) }
        }
        if let s = try? JSONDecoder().decode(AppState.self, from: data) { return s }
        // 讀不出來的檔案改名留著，不要蓋掉
        let broken = url.deletingLastPathComponent()
            .appendingPathComponent("state.broken-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: broken)
        return AppState()
    }

    func save() {
        if let url = fileURL {
            // AppState 是值型別，這裡複製一份就好；編碼和寫檔丟背景（效能審查 2026-11-26 第四節）
            let snapshot = state
            Store.writer.async {
                if let data = try? JSONEncoder().encode(snapshot) {
                    try? data.write(to: url, options: .atomic)
                }
            }
        }
        onSaved?(state, today)
        syncAchievements()
    }

    func exportJSON() -> String {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        guard let data = try? e.encode(state) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }

    /// 貼原型匯出的那段文字，或這個 app 匯出的（v1、v2 都可以）。要有 logs 或 records 才算。
    /// 蓋掉之前先自動寫一份「還原前」的備份。
    @discardableResult
    func importJSON(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = trimmed.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              obj["logs"] != nil || obj["records"] != nil,
              let s = try? JSONDecoder().decode(AppState.self, from: data) else { return false }
        let hadData = state.habit != nil || !state.records.isEmpty
        let previous = state
        let backup = hadData ? writeBackup(tag: "還原前") : nil
        state = s
        state.migrateFields()
        #if !DEBUG
        state.dayOffset = 0
        #endif
        endTravel()
        state.ensureSlimes()
        save()
        if hadData {
            // 蓋掉之前有東西：提示條給「復原」，讀那份還原前的備份回來（4-05）
            beforeImport = (backup, previous)
            show("還原好了", icon: "square.and.arrow.down", action: "復原") { [weak self] in self?.undoImport() }
        } else {
            show("還原好了")
        }
        return true
    }

    /// 匯入之前的那份：備份檔寫到哪（寫不出來是 nil）、還有記憶體裡的一份
    @ObservationIgnored private var beforeImport: (url: URL?, state: AppState)? = nil

    /// 匯入之後按「復原」：讀還原前的備份檔；讀不到就用記憶體裡那份
    func undoImport() {
        guard let b = beforeImport else { return }
        beforeImport = nil
        var back = b.state
        if let url = b.url, let data = try? Data(contentsOf: url),
           let s = try? JSONDecoder().decode(AppState.self, from: data) {
            back = s
        }
        state = back
        state.migrateFields()
        state.ensureSlimes()
        save()
    }

    // MARK: 種

    /// 「加一個習慣」那頁開著：種下去時現在這個不收掉，放進 others 一起養。不存檔
    var addingHabit = false

    /// 同時最多養幾個：免費 2 個，完整版 5 個（docs/完整版買斷-規格.md）
    static let freeHabits = 2
    static let fullHabits = 5
    var maxHabits: Int { Purchases.shared.isFull ? Store.fullHabits : Store.freeHabits }
    var canAddHabit: Bool { state.growing.count < maxHabits }

    /// 種下去。一般是換掉現在這個（收進 pastHabits，放手測試、試兩週跟著停；紀錄都留著）；
    /// addingHabit 時現在這個放進 others 一起養，新的變成現在看的
    func plant(floor: String, trigger: String, estimatedDays: Int? = nil,
               rival: String = "", block: String = "", reward: String = "", name: String = "",
               backup: String = "") {
        let t = today
        let st = stamp()
        let alongside = addingHabit && canAddHabit
        addingHabit = false
        // 前面的先補齊，才知道哪幾隻用過了
        state.ensureSlimes()
        let inherit = state.nextInherit(today: t)
        if alongside, let current = state.habit {
            state.others.append(current)
        } else if let old = state.habit {
            // 沒有判定，只是收掉
            if let lg = state.letgo { addMark(.letgoEnd, habit: old.id, prior: lg.prior) }
            stopTrials(of: old.id)
            if !state.pastHabits.contains(where: { $0.id == old.id }) { state.pastHabits.append(old) }
        }
        // 上一個習慣讓提醒退場了：新的重新開始每天提醒
        if state.marks.last(where: { $0.kind.isReminder })?.kind == .remindOff { state.settings.check = true }
        state.justDug = nil
        vineGrow = false
        // backup：範本或對答裡選好的「不順的時候」。空的就照下面補預設
        var fresh = Habit(floor: floor, trigger: trigger, planted: t,
                          backup: backup.trimmingCharacters(in: .whitespacesAndNewlines),
                          id: makeID("hab"), plantedAt: st.at, tz: st.tz,
                          estimatedDays: estimatedDays, rival: rival, block: block, reward: reward,
                          name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        // 一開始就全部設定好：規劃時沒想到的欄位照這類習慣補上預設，我的習慣頁點一下就能換（多米 2026-12-10）
        HabitPresets.fillEmpty(&fresh)
        state.habit = fresh
        state.addSlime(for: fresh, inherit: inherit)
        state.nextGene = nil
        if let i = state.queue.firstIndex(of: floor) { state.queue.remove(at: i) }
        save()
        show("開始養了。做完最小一步，就按住。")
    }

    // MARK: 記

    /// 加一筆。habit 不給就是現在看的那個（Siri 可以記別的在養的）
    private func addRecord(_ kind: LogKind, day: DayKey, source: RecordSource, reason: String? = nil, habit: String? = nil) {
        guard let id = habit ?? state.habit?.id else { return }
        let st = stamp()
        state.records.append(DayRecord(id: makeID("rec"), habit: id, kind: kind, day: day,
                                       at: st.at, tz: st.tz, source: source, reason: reason))
    }

    /// 回傳這一節是不是「回來」（要開花）
    @discardableResult
    func logToday(source: RecordSource = .hold) -> Bool {
        let t = today
        guard state.habit != nil, state.log(on: t) == nil else { return false }
        addRecord(.done, day: t, source: source)
        let ret = state.isReturn(t)
        vineGrow = true
        save()
        return ret
    }

    var canBackfillYesterday: Bool {
        guard let h = state.habit else { return false }
        let y = today.adding(-1)
        return state.log(on: y) == nil && y >= h.planted
    }

    func backfillYesterday() {
        backfill(day: today.adding(-1))
    }

    /// 補記那天有做（規則照舊：補得到的只有昨天）
    func backfill(day: DayKey) {
        guard day == today.adding(-1), canBackfillYesterday else { return }
        addRecord(.done, day: day, source: .backfill)
        vineGrow = false
        save()
        show("昨天補上了。")
    }

    func leaveToday(reason: String) { skip(day: today, reason: reason) }

    /// 回來卡答完（或收掉）。那幾天照樣算漏掉，只記下理由
    func closeGap(_ gap: PendingGap, reason: String) {
        guard let h = state.habit, !state.habitGaps.contains(where: { $0.covers(gap.to) }) else { return }
        let st = stamp()
        state.gaps.append(Gap(id: makeID("gap"), habit: h.id, from: gap.from, to: gap.to,
                              reason: reason.trimmingCharacters(in: .whitespacesAndNewlines), at: st.at, tz: st.tz))
        save()
    }

    /// 今天和昨天可以改；放手測試中、剛挖出來、種下去之前不行
    func canEdit(day: DayKey) -> Bool {
        guard let h = state.habit, state.justDug == nil, state.letgo == nil else { return false }
        return day >= h.planted && day <= today && day >= today.adding(-1)
    }

    /// 那天跳過。理由可以是空的
    func skip(day: DayKey, reason: String) {
        guard canEdit(day: day), state.log(on: day) == nil else { return }
        addRecord(.leave, day: day, source: day == today ? .hold : .backfill,
                  reason: reason.trimmingCharacters(in: .whitespacesAndNewlines))
        save()
    }

    /// 撤銷那天記的（今天或昨天）
    func undo(day: DayKey) {
        guard canEdit(day: day) else { return }
        strike(day)
    }

    /// 今天頁右上「復原」。撤掉的是記好的一節，提示條給「還原」，還原用原本的時間（3-08）
    func undoToday() {
        let id = state.habit?.id
        let trips = state.outings.filter { $0.habit == id && $0.day == today }
        let far = state.trips.last { $0.habit == id }
        let struck = strike(today)
        guard struck.contains(where: { $0.kind == .done }) else { return }
        show("撤掉這一天了", icon: "arrow.uturn.backward", action: "還原") { [weak self] in self?.restore(struck, trips: trips, far: far) }
    }

    /// 標記，不刪（原則 3）。回傳撤掉的那幾筆（撤掉之前的樣子）
    @discardableResult
    private func strike(_ day: DayKey) -> [DayRecord] {
        guard let h = state.habit else { return [] }
        let at = stamp().at
        var struck: [DayRecord] = []
        for i in state.records.indices where state.records[i].habit == h.id && state.records[i].day == day && state.records[i].isActive {
            struck.append(state.records[i])
            state.records[i].deletedAt = at
        }
        // 那天出的門一起收回
        state.outings.removeAll { $0.habit == h.id && $0.day == day }
        // 出遠門也是：出發那天撤掉就當沒去，之後的只收回那天的便當
        state.trips.removeAll { $0.habit == h.id && $0.start == day }
        for i in state.trips.indices where state.trips[i].habit == h.id {
            state.trips[i].packs.removeAll { $0.day == day }
            // 收回的那張看過了的話，補上來的那張還是要跳
            let start: DayKey = state.trips[i].start
            let cards: Int = state.farCards(today: today).filter { $0.habit == h.id && $0.start == start }.count
            state.trips[i].seen = min(state.trips[i].seen ?? 0, cards)
        }
        // 撤掉最後一個便當，牠就還沒到家：今天彈出去的那次不算
        // today 會讀 state，不能在改 state 的閉包裡叫（會閃退），先存起來
        let now: DayKey = today
        if state.isTraveling(h.id, today: now) {
            state.outings.removeAll { $0.habit == h.id && $0.day == now }
        }
        save()
        return struck
    }

    /// 提示條「還原」：撤掉的那幾筆照原本的時間、來源再加回去（撤銷的那筆留著，原則 3）。
    /// 那天已經又記了就不動
    func restore(_ records: [DayRecord], trips: [Outing] = [], far: Trip? = nil) {
        var changed = false
        for r in records {
            guard !state.records.contains(where: { $0.habit == r.habit && $0.day == r.day && $0.isActive }) else { continue }
            var copy = r
            copy.id = makeID("rec")
            copy.deletedAt = nil
            state.records.append(copy)
            changed = true
        }
        guard changed else { return }
        for trip in trips where !state.outings.contains(where: { $0.habit == trip.habit && $0.day == trip.day }) {
            state.outings.append(trip)
        }
        if let far {
            if let i = state.trips.firstIndex(where: { $0.habit == far.habit && $0.start == far.start }) {
                state.trips[i] = far
            } else if state.currentTrip(today: today) == nil {
                state.trips.append(far)
            }
        }
        vineGrow = false
        save()
    }

    /// 上一次請假寫的原因
    var lastLeaveReason: String? {
        let leaves = state.activeRecords.filter { $0.kind == .leave }.sorted { $0.day < $1.day }
        guard let r = leaves.last?.reason, !r.isEmpty else { return nil }
        return r
    }

    /// 今天還能記的：在養、今天還沒記也沒跳過、沒在放手、不是剛挖出來那個（照種下去的先後）
    var loggableHabits: [Habit] { state.loggable(today: today) }

    /// 捷徑「記今天做了」回給 Siri 的那一句（跟畫面上的狀態機同一個順序）。
    /// habitID 不給：現在看的那個還沒記就記它，不然記還沒記的那一個（兩個以上由 LogNodeIntent 先問，5-01）；
    /// 都記了就照現在看的那個回。記別的習慣不會換掉今天頁在看的那個
    func shortcutLog(habitID: String? = nil) -> String {
        let t = today
        let open = state.loggable(today: t)
        let current = state.habit?.id
        let picked: String?
        if let habitID {
            picked = habitID
        } else if let c = current, open.contains(where: { $0.id == c }) {
            picked = c
        } else {
            picked = open.first?.id ?? current
        }
        guard let id = picked, let h = state.growing.first(where: { $0.id == id }) else {
            return "還沒開始養。先打開習慣史萊姆養一個。"
        }
        let v = state.viewing(id)
        if v.justDug != nil { return "牠剛畢業了。先打開習慣史萊姆養下一個。" }
        if v.letgo != nil { return "放手測試中，照常做就好，不用記。" }
        if let log = v.log(on: t) {
            return log.t == .leave ? "今天跳過了。" : "今天已經做過了。"
        }
        addRecord(.done, day: t, source: .shortcut, habit: id)
        let after = state.viewing(id)
        let isReturn = after.isReturn(t)
        if id == current { vineGrow = true }
        save()
        let n = after.stats(today: t).nodes
        return GlanceCopy.t(isReturn ? .siriReturn : .siriDone, ["floor": h.floor, "n": "\(n)"])
    }

    /// 從外部來源記那天做了（小工具、手錶、健康 App 共用）。記成了回 true。
    /// 那天已經有紀錄（做了或跳過）就不動，所以同一天重複叫只算一次；種下去之前、還沒到的日子、
    /// 剛畢業的那隻、放手期間都不記。健康 App 記的那天被使用者復原過，就不再自動記回去。
    /// habitId 可以是在養的任何一個，不會換掉今天頁在看的那個
    @discardableResult
    func recordExternal(habitId: String, day: DayKey, source: RecordSource) -> Bool {
        let t = today
        guard let h = state.growing.first(where: { $0.id == habitId }) else { return false }
        guard day >= h.planted, day <= t else { return false }
        let v = state.viewing(habitId)
        guard v.justDug == nil, v.log(on: day) == nil else { return false }
        guard !v.letgoRuns.contains(where: { HealthSync.covers($0, day) }) else { return false }
        if source == .health, HealthSync.wasUndone(state.records, habit: habitId, day: day) { return false }
        addRecord(.done, day: day, source: source, habit: habitId)
        if habitId == state.habit?.id, day == t { vineGrow = true }
        save()
        return true
    }

    // MARK: 開始四問、訊號

    func recordReview(scores: [Double]) {
        guard let h = state.habit else { return }
        let st = stamp()
        state.reviews.append(WeeklyReview(date: today, scores: scores, id: makeID("rev"), habit: h.id, at: st.at, tz: st.tz))
        save()
    }

    private func addMark(_ kind: Mark.Kind, habit: String?, prior: Int? = nil, recalled: Int? = nil, pass: Bool? = nil) {
        let st = stamp()
        state.marks.append(Mark(id: makeID("mark"), habit: habit, kind: kind, day: today, at: st.at, tz: st.tz,
                                prior: prior, recalled: recalled, pass: pass))
    }

    func setPressure(_ v: Bool) {
        guard let h = state.habit else { return }
        addMark(v ? .pressureYes : .pressureNotYet, habit: h.id)
        save()
    }

    func startLetGo() {
        guard let h = state.habit else { return }
        addMark(.letgoStart, habit: h.id, prior: state.doneInLast14Days(today: today))
        save()
        show("接下來兩週照常做，不用記。")
    }

    /// 放手兩週到了，憑感覺回想做了幾天。nil 是「記不清楚」：這次不算過
    func finishLetGo(days: Int?) {
        guard let h = state.habit, let lg = state.letgo else { return }
        let pass = days.map { $0 >= lg.prior - 2 } ?? false
        addMark(.letgoEnd, habit: h.id, prior: lg.prior, recalled: days, pass: pass)
        save()
        if days == nil {
            show(Copy.t(.p4unsure))
        } else {
            show(Copy.t(pass ? .p4pass : .p4fail))
        }
        page = 1
    }

    /// 兩週就是兩週，沒有提早結束
    var showLetGoEnd: Bool {
        guard state.letgo != nil else { return false }
        return (state.letgoDaysLeft(today: today) ?? 1) <= 0
    }

    // MARK: 打開 app 自動問

    private func askKey(_ a: AutoAsk) -> String? {
        state.habit.map { "shuji.ask.\(a.rawValue).\($0.id)" }
    }

    /// 現在要不要跳一張出來。跳過的話隔幾天再問（AutoAsk.cooldown）。問過回來卡那天，其他都不問
    func nextAsk() -> AutoAsk? {
        if daysSinceAsked(.back) == 0 { return nil }
        return state.autoAsks(today: today).first { a in
            guard let n = daysSinceAsked(a) else { return true }
            return n >= a.cooldown
        }
    }

    private func daysSinceAsked(_ a: AutoAsk) -> Int? {
        guard let key = askKey(a),
              let last = UserDefaults.standard.string(forKey: key).flatMap({ DayKey($0) }) else { return nil }
        return abs(DayKey.days(from: last, to: today))
    }

    func markAsked(_ a: AutoAsk) {
        guard let key = askKey(a) else { return }
        UserDefaults.standard.set(today.string, forKey: key)
    }

    // MARK: 自動問的時機（03 第 3 項）

    /// 這次打開已經跳過一張了：每次打開最多一張，其他排到下次（順序照 autoAsks）
    @ObservationIgnored private(set) var askedThisOpen = false
    /// 今天頁記好、烤好剝開播完就加一；RootView 看到變了才問，不擋地瓜
    private(set) var askSignal = 0

    /// 今天頁：記好的動畫播完了，可以問了
    func readyToAsk() { askSignal &+= 1 }

    /// 這次打開要跳哪一張。今天記好了才問；跳了就記下問過，這次打開不再跳
    func takeAsk() -> AutoAsk? {
        guard !askedThisOpen, state.log(on: today)?.t == .done, let a = nextAsk() else { return nil }
        askedThisOpen = true
        markAsked(a)
        return a
    }

    /// 進背景：下次打開重新算「這次打開」
    func endOpen() { askedThisOpen = false }

    // MARK: 不順的時候

    private static func backupKey(_ habit: String) -> String { "shuji.ask.backup.\(habit)" }

    /// 要不要在回來卡後面問「下次怎麼辦」：還沒想過、最近兩週也沒問過
    var shouldOfferBackup: Bool {
        guard let h = state.habit, !h.isOwn(.backup) else { return false }
        guard let last = UserDefaults.standard.string(forKey: Store.backupKey(h.id)).flatMap({ DayKey($0) }) else { return true }
        return abs(DayKey.days(from: last, to: today)) >= 14
    }

    func markBackupOffered() {
        guard let h = state.habit else { return }
        UserDefaults.standard.set(today.string, forKey: Store.backupKey(h.id))
    }

    // MARK: 提醒、竹籃

    /// 設定裡自己開關：從每天提醒重新算
    func setReminder(_ on: Bool) {
        state.settings.check = on
        if let h = state.habit { addMark(.remindDaily, habit: h.id) }
        save()
    }

    /// 提醒退場：這件事不用再提醒了
    func stopReminder() {
        guard let h = state.habit else { return }
        state.settings.check = false
        addMark(.remindOff, habit: h.id)
        save()
    }

    /// 回到 app 時看一下提醒該不該換一段
    func settleReminder() {
        guard let h = state.habit, let kind = state.reminderShift(today: today) else { return }
        addMark(kind, habit: h.id)
        save()
    }

    /// 竹籃那一句。連兩次有點掉了，就排到最前面，不搶正在種的。
    /// 問的是農場的居民：說一次掉了就排
    func answerBasket(_ p: Potato, still: Bool) {
        let st = stamp()
        let resident = state.isResident(p, today: today)
        state.checks.append(BasketCheck(id: makeID("chk"), potato: p.key, day: today, still: still, at: st.at, tz: st.tz))
        if state.faded(p) || (resident && !still), !state.queue.contains(p.floor) {
            state.queue.insert(p.floor, at: 0)
            show("排到下一個養。")
        }
        save()
    }

    // MARK: 挖

    /// 挖地瓜：地瓜照存當時的數字；習慣搬進 pastHabits；每天的紀錄全部留著（04 邊界 25）
    func dig() {
        let t = today
        guard let h = state.habit else { return }
        writeBackup(tag: "畢業")
        let st = state.stats(today: t)
        let p = Potato(floor: h.floor, trigger: h.trigger, nodes: st.nodes, ret: st.ret,
                       days: DayKey.days(from: h.planted, to: t) + 1, planted: h.planted, dug: t,
                       id: makeID("pot"), habit: h.id)
        state.basket.insert(p, at: 0)
        state.justDug = p
        if !state.pastHabits.contains(where: { $0.id == h.id }) { state.pastHabits.append(h) }
        stopTrials(of: h.id)
        save()
        page = 1
    }

    /// 家譜上選：下一顆蛋帶這個基因
    func chooseNextGene(_ ref: GeneRef) {
        state.nextGene = ref
        save()
    }

    // MARK: 史萊姆的名字（docs/史萊姆-不無聊五樣-規格.md）

    /// 給牠取名字：去頭尾空白、最長 8 個字；空的就清掉，回到角色名。取了就算問過
    func renameSlime(_ habitID: String, to name: String) {
        // 還沒派到的先補，才有地方記
        if !state.slimes.contains(where: { $0.habit == habitID }) { state.ensureSlimes() }
        guard let i: Int = state.slimes.firstIndex(where: { $0.habit == habitID }) else { return }
        state.slimes[i].name = SlimeRule.cleanName(name)
        state.slimes[i].asked = true
        save()
    }

    /// 取名字那張卡問過了：取不取都記，之後不再自己彈
    func markSlimeAsked(_ habitID: String) {
        if !state.slimes.contains(where: { $0.habit == habitID }) { state.ensureSlimes() }
        guard let i: Int = state.slimes.firstIndex(where: { $0.habit == habitID }) else { return }
        guard state.slimes[i].asked != true else { return }
        state.slimes[i].asked = true
        save()
    }

    // MARK: 彈出窗外（Fling.swift）

    /// 帶回來的明信片正開著：自動問的卡先等它收掉。不存檔
    var postcardOpen: Bool = false

    /// 今天頁窗外畫哪一扇（HomeView.shown）
    var homeView: HomeView {
        let out: HomeSpot? = state.habit.flatMap { state.outSpot($0.id, today: today) }
        return HomeView.shown(today, picked: state.settings.homeView, full: Purchases.shared.isFull, out: out)
    }

    /// 現在有效的那一扇：沒挑、沒買、退款都是 nil（每週自動換）
    var pickedHomeView: HomeView? {
        HomeView.picked(state.settings.homeView, full: Purchases.shared.isFull)
    }

    /// 牠出門了，落在哪裡。今天已經出去過、今天還沒做都不算
    func sendOut(_ habitID: String, to spot: HomeSpot) {
        guard state.canFling(habitID, today: today) else { return }
        state.outings.append(Outing(habit: habitID, day: today, spot: spot.id, leftAt: now().timeIntervalSince1970))
        save()
    }

    /// 明信片看過了：以前帶回來的一起算看過
    func markPostcardSeen(_ habitID: String) {
        var changed = false
        for i in state.outings.indices
        where state.outings[i].habit == habitID && state.outings[i].day < today && state.outings[i].seen != true {
            state.outings[i].seen = true
            changed = true
        }
        if changed { save() }
    }

    // MARK: 出遠門（Trip.swift）

    /// 氣球來了可以去哪；空的就是沒來
    var tripPlaces: [HomeView] { state.tripPlaces(today: today, outside: homeView) }

    /// 坐上氣球。跟彈出窗外一樣要今天做過、還沒出去
    func startTrip(_ habitID: String, to place: HomeView) {
        guard state.canFling(habitID, today: today), tripPlaces.contains(place) else { return }
        state.trips.append(Trip(habit: habitID, start: today, place: place.rawValue))
        save()
    }

    /// 今天的便當放什麼；nil 是只放果凍
    func packLunch(_ habitID: String, _ item: Keepsake?) {
        guard state.lunchWaiting(habitID, today: today),
              item.map({ state.lunchChoices(today: today).contains($0) }) ?? true,
              let trip = state.currentTrip(today: today),
              let i = state.trips.lastIndex(where: { $0.habit == habitID && $0.start == trip.start }) else { return }
        state.trips[i].packs.append(Lunch(day: today, item: item))
        save()
    }

    /// 遠門的明信片看過了
    func markFarCardSeen(_ card: FarCard) {
        guard let i = state.trips.lastIndex(where: { $0.habit == card.habit && $0.start == card.start }) else { return }
        state.trips[i].seen = state.farCards(today: today).filter { $0.habit == card.habit && $0.start == card.start }.count
        save()
    }

    private func stopTrials(of habit: String) {
        for i in state.trials.indices where state.trials[i].habit == habit && state.trials[i].status == .running {
            state.trials[i].status = .stopped
        }
    }

    /// 挖出來之後沒有別的在養：今天頁直接打開整頁對答種一個（取消就停在今天頁的空狀態）
    var plantRequested = false

    /// 挖出來那頁按「種下一個」：還有別的在養就換到那個，沒有就打開種一個
    func plantNext() {
        state.justDug = nil
        state.habit = state.others.isEmpty ? nil : state.others.removeFirst()
        if state.habit == nil { plantRequested = true }
        save()
    }

    // MARK: 同時養好幾個

    /// 切換選單：換成看另一個。兩個交換位置，紀錄、藤、田都跟著習慣編號走。
    /// 剛挖出來那頁切走：挖出來的那個已經在竹籃，不放回去（跟「種下一個」一樣，只是挑哪一個）
    func switchHabit(to id: String) {
        guard let i = state.others.firstIndex(where: { $0.id == id }) else { return }
        let next = state.others.remove(at: i)
        if state.justDug != nil {
            state.justDug = nil
        } else if let current = state.habit {
            state.others.insert(current, at: i)
        }
        state.habit = next
        vineGrow = false
        save()
    }

    /// 剛收起的那一個（提示條「復原」用）
    private struct ShelveUndo {
        var habit: Habit
        /// 這次才放進 pastHabits 的
        var addedToPast: Bool
        /// 放手中收起補的那一筆結束
        var markID: String?
        /// 跟著停掉的試兩週
        var trials: [String]
    }
    @ObservationIgnored private var lastShelve: ShelveUndo? = nil

    /// 收起現在這個：不問、直接收（可以復原，03 第 1 項）。跟換習慣一樣收進 pastHabits
    /// （竹籃「種到一半的」找得到，可以種回來），換到下一個；最後一個收起來今天頁是空狀態
    func shelveHabit() {
        guard let h = state.habit else { return }
        var markID: String? = nil
        if let lg = state.letgo {
            addMark(.letgoEnd, habit: h.id, prior: lg.prior)
            markID = state.marks.last?.id
        }
        let trials = state.trials.filter { $0.habit == h.id && $0.status == .running }.map(\.id)
        stopTrials(of: h.id)
        let added = !state.pastHabits.contains(where: { $0.id == h.id })
        if added { state.pastHabits.append(h) }
        state.habit = state.others.isEmpty ? nil : state.others.removeFirst()
        vineGrow = false
        lastShelve = ShelveUndo(habit: h, addedToPast: added, markID: markID, trials: trials)
        save()
        show("收起來了", icon: "tray.and.arrow.down", action: "復原") { [weak self] in self?.undoShelve() }
    }

    /// 提示條「復原」：剛收起的那個回到現在看的，換上來的那個放回一起養的最前面
    func undoShelve() {
        guard let u = lastShelve else { return }
        lastShelve = nil
        guard !state.growing.contains(where: { $0.id == u.habit.id }) else { return }
        if let current = state.habit { state.others.insert(current, at: 0) }
        state.habit = u.habit
        if u.addedToPast { state.pastHabits.removeAll { $0.id == u.habit.id } }
        if let m = u.markID { state.marks.removeAll { $0.id == m } }
        for i in state.trials.indices where u.trials.contains(state.trials[i].id) {
            state.trials[i].status = .running
        }
        plantRequested = false
        vineGrow = false
        save()
    }

    // MARK: 排隊

    func addQueue(_ s: String) {
        let v = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { return }
        state.queue.append(v)
        save()
    }

    /// 排隊的那個已經拿去種了
    func removeQueue(_ s: String) {
        guard let i = state.queue.firstIndex(of: s) else { return }
        removeQueue(at: i)
    }

    /// 種到一半的那個排到下一個種（排在最前面，不搶正在種的）。已經在排隊就不動
    func queueUnfinished(_ u: UnfinishedHabit) {
        let floor = u.habit.floor
        guard !state.queue.contains(floor) else {
            show("已經在排隊了。")
            return
        }
        state.queue.insert(floor, at: 0)
        save()
        show("排到下一個養。")
    }

    /// 種回來：同一句、同一個時機重新種。現在種著的收起來，跟一般換習慣一樣，紀錄都留著
    func replantUnfinished(_ u: UnfinishedHabit) {
        // 還有位子就一起養，不換掉現在的
        addingHabit = state.habit != nil && canAddHabit
        plant(floor: u.habit.floor, trigger: u.habit.trigger, rival: u.habit.rival, block: u.habit.block,
              reward: u.habit.reward, name: u.habit.name)
        page = 1
    }

    func removeQueue(at i: Int) {
        guard state.queue.indices.contains(i) else { return }
        state.queue.remove(at: i)
        save()
    }

    // MARK: 設定

    /// 從今天、田、這週的田過來改開關句：先推設定、再推開關句那頁（返回會先到設定，再回原本那一頁）。
    /// 設定不是一頁了（2026-12-22），所以不換頁
    func openSentence(_ target: SettingsTarget?) {
        settingsTarget = target
        route = [.settings, .sentence]
    }

    /// 改開關句：每個改到的欄位留一筆改版（原值、新值、從哪裡改）
    func updateHabit(via: HabitChange.Via = .settings, _ change: (inout Habit) -> Void) {
        guard var h = state.habit else { return }
        let before = h
        change(&h)
        // 改過的欄位就是自己的了，不再算 app 補的預設
        for f in HabitPresets.Field.allCases where before.presetValue(f) != h.presetValue(f) {
            h.presets.removeAll { $0 == f.rawValue }
        }
        state.habit = h
        let source = pendingVia ?? via
        pendingVia = nil
        let st = stamp()
        for f in HabitFieldName.allCases {
            let a = before.value(f), b = h.value(f)
            if a != b {
                state.changes.append(HabitChange(id: makeID("chg"), habit: h.id, field: f, from: a, to: b,
                                                 day: today, at: st.at, tz: st.tz, via: source))
            }
        }
        save()
    }

    /// 我的習慣頁：從選項挑一個（或自己寫一句）。挑了跟預設一樣的也算自己選過
    func setHabitField(_ f: HabitPresets.Field, _ value: String) {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { return }
        updateHabit {
            $0.setPresetValue(f, v)
            $0.presets.removeAll { $0 == f.rawValue }
        }
    }

    func setTravel(_ on: Bool) {
        guard on != state.travel else { return }
        addMark(on ? .travelOn : .travelOff, habit: nil)
        save()
    }

    /// 加一個跳過的理由。空的、重複的、滿 8 個就不加
    @discardableResult
    func addSkipReason(_ s: String) -> Bool {
        let before = state.settings.skipReasons
        let after = Settings.cleanSkipReasons(before + [s])
        guard after != before else { return false }
        updateSettings { $0.skipReasons = after }
        return true
    }

    func removeSkipReason(_ s: String) {
        updateSettings { v in v.skipReasons.removeAll { $0 == s } }
    }

    func updateSettings(_ change: (inout Settings) -> Void) {
        change(&state.settings)
        save()
    }

    func wipe() {
        achievements.reset()
        state = AppState()
        save()
        page = 1
    }

    // MARK: 這週的田

    /// 打開這週的田：記一筆看過；這週要出的觀察第一次出現時存下來（數字照存）；到期的試兩週把結果照存
    @discardableResult
    func openReport(from: String) -> WeekReport? {
        let t = today
        guard let h = state.habit, var report = state.weekReport(today: t) else { return nil }
        let st = stamp()
        if !state.seen.contains(where: { $0.habit == h.id && $0.week == report.end && $0.from == from }) {
            state.seen.append(ReportSeen(id: makeID("seen"), habit: h.id, week: report.end, at: st.at, tz: st.tz, from: from))
        }
        switch report.observation {
        case .finding(let f) where f.recorded == nil:
            let o = Insight(id: makeID("obs"), habit: h.id, kind: f.kind, week: report.end,
                                shownAt: st.at, tz: st.tz, counts: f.counts, low: f.low, subject: f.subject,
                                metricVersion: MetricVersion.current, shown: true,
                                cause: nil, action: nil, note: nil, trial: nil)
            state.observations.append(o)
        case .trialResult(let r) where r.trial.after == nil:
            if let i = state.trials.firstIndex(where: { $0.id == r.trial.id }) {
                state.trials[i].after = r.after
            }
        default:
            break
        }
        save()
        report = state.weekReport(today: t) ?? report
        return report
    }

    private func updateObservation(_ id: String, _ change: (inout Insight) -> Void) {
        guard let i = state.observations.firstIndex(where: { $0.id == id }) else { return }
        change(&state.observations[i])
        save()
    }

    func answerCause(_ id: String, _ cause: String) {
        updateObservation(id) { $0.cause = cause }
    }

    func answerAction(_ id: String, _ action: String) {
        updateObservation(id) { $0.action = action }
    }

    func answerNote(_ id: String, _ note: String) {
        let v = note.trimmingCharacters(in: .whitespacesAndNewlines)
        updateObservation(id) { $0.note = v.isEmpty ? nil : v }
    }

    /// 她按「好，試試看」：試兩週一筆（照觀察當時那一組的天數當試之前）
    @discardableResult
    func startTrial(from observationID: String) -> Trial? {
        guard let h = state.habit, let o = state.observations.first(where: { $0.id == observationID }),
              o.kind == .weekend, let action = o.action, let low = o.low,
              let before = o.counts[low] else { return nil }
        let t = today
        let trial = Trial(id: makeID("try"), habit: h.id, observation: o.id, kind: o.kind, group: low,
                          change: action, start: t, end: t.adding(Threshold.trialDays), status: .running,
                          before: before, after: nil, conclusion: nil, concludedAt: nil)
        state.trials.append(trial)
        updateObservation(o.id) { $0.trial = trial.id }
        return trial
    }

    /// 試兩週的結論。「再看兩週」：這一筆收掉，接著開一筆新的兩週（不覆寫）
    func concludeTrial(_ id: String, _ conclusion: String) {
        guard let i = state.trials.firstIndex(where: { $0.id == id }) else { return }
        let t = today
        var trial = state.trials[i]
        if trial.after == nil { trial.after = state.trialResult(trial, today: t).after }
        trial.status = .done
        trial.conclusion = conclusion
        trial.concludedAt = stamp().at
        state.trials[i] = trial
        if conclusion == "again" {
            let next = Trial(id: makeID("try"), habit: trial.habit, observation: trial.observation, kind: trial.kind,
                             group: trial.group, change: trial.change, start: t, end: t.adding(Threshold.trialDays),
                             status: .running, before: trial.before, after: nil, conclusion: nil, concludedAt: nil)
            state.trials.append(next)
        }
        save()
    }

    /// 先不試了：不追問、不給結論
    func stopTrial(_ id: String) {
        guard let i = state.trials.firstIndex(where: { $0.id == id }) else { return }
        state.trials[i].status = .stopped
        save()
    }

    // MARK: 測試區（只有 DEBUG 建置有）

    func advance(days: Int) {
        state.dayOffset += days
        save()
        show("到了" + today.long)
    }

    func resetOffset() {
        state.dayOffset = 0
        save()
    }

    func loadDemo() {
        state = AppState.demo(today: today, settings: state.settings, dayOffset: state.dayOffset)
        state.ensureSlimes()
        save()
        page = 1
        show("載入示範資料：養了 45 天。")
    }

    // MARK: 提示

    /// 提示條：一句過去式，可以帶一個圖示和一顆文字鈕（按了做 perform）。
    /// 舊的 show("…") 照樣能用。讀屏開著時不自動收，由 RootView 念出來。
    func show(_ message: String, icon: String? = nil, action: String? = nil, perform: (() -> Void)? = nil) {
        let act = perform == nil ? nil : action
        toast = message
        toastIcon = icon
        toastAction = act
        toastPerform = act == nil ? nil : perform
        toastSerial &+= 1
        toastTask?.cancel()
        toastTask = nil
        guard !screenReaderOn() else { return }
        let seconds = Store.toastSeconds(message, hasAction: act != nil)
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.dismissToast()
        }
    }

    static func voiceOverRunning() -> Bool {
        #if canImport(UIKit)
        return UIAccessibility.isVoiceOverRunning
        #else
        return false
        #endif
    }

    /// 停多久：照字數算，一個字 0.2 秒，最少 2 秒、最多 8 秒；帶按鈕的至少 4 秒（數字上真機再定）
    nonisolated static func toastSeconds(_ text: String, hasAction: Bool) -> Double {
        let s = min(8, max(2, 1 + Double(text.count) * 0.2))
        return hasAction ? max(4, s) : s
    }

    /// 按了提示條上的文字鈕：先收掉再做（做的事可以再出一條新的）
    func tapToastAction() {
        let p = toastPerform
        dismissToast()
        p?()
    }

    func dismissToast() {
        toastTask?.cancel()
        toastTask = nil
        toast = nil
        toastIcon = nil
        toastAction = nil
        toastPerform = nil
    }
}

extension Habit {
    func value(_ f: HabitFieldName) -> String {
        switch f {
        case .trigger: return trigger
        case .floor: return floor
        case .backup: return backup
        case .travelFloor: return travelFloor
        case .why: return why
        }
    }
}
