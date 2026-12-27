import Foundation

// 牠講的話、你不在的時候（docs/史萊姆-不無聊五樣-規格.md）。全部句子另外列在 docs/史萊姆-牠講的話.md。
// 全部是純函式，today 由外面傳進來；選哪一句用習慣編號加日期算，沒有亂數，同一天打開幾次都一樣。
//
// 十隻的個性（plain 情境各有自己的幾句）：
//   琥珀 honey：黏人        玉 mint：坐不住       紫水晶 taro：愛發呆
//   紅玉髓 peach：愛乾淨      黑曜石 xiancao：話很少    青金石 diedou：愛問
//   月光石 qishui：急性子     砂岩 buding：貪吃       大理石 tangyuan：膽小
//   花崗岩 zhennai：愛漂亮
//
// 寫法：牠是一隻小東西，講吃的、睡的、今天的事。一句最多 14 個字（SlimeLines.maxLength）。
// 不講道理、不鼓勵、不誇獎使用者；不講沒做的日子、不講餓；不用插值。
// 牠吃的是地瓜，一次一顆（2026-12-26 多米：地瓜看不出是什麼，換回地瓜）。

// MARK: - 情境

/// 今天那一句是哪一種。一天只算一個，優先順序 hatched、learned、back、nearGrow、monday、plain
enum SlimeSituation: String, CaseIterable, Equatable {
    /// 平常
    case plain
    /// 星期一
    case monday
    /// 上一次在兩天前或更早
    case back
    /// 今天這一次剛學會動作
    case learned
    /// 再 3 天內長大
    case nearGrow
    /// 第一天，剛孵出來
    case hatched
}

// MARK: - 你不在的時候

/// 今天還沒做的時候窗台上多出來的小東西。不存、不累積，做完就沒了
enum SlimeTrace: String, CaseIterable, Equatable {
    case hole, pebble, mud, leaf

    var line: String {
        switch self {
        case .hole: return "你不在的時候，牠搬了兩本書來。"
        case .pebble: return "你不在的時候，牠撿到一顆石頭。"
        case .mud: return "你不在的時候，牠去花盆裡滾過。"
        case .leaf: return "不知道哪來的葉子，牠頂了一整天。"
        }
    }
}

// MARK: - 句子

enum SlimeLines {
    /// 一句最多幾個字（標點也算）
    static let maxLength = 14

    /// 大家共用的
    static func shared(_ situation: SlimeSituation) -> [String] {
        switch situation {
        case .plain:
            return [
                "地瓜是甜的。",
                "今天這顆有點燙。",
                "吃完想打一個嗝。",
                "我剛剛看到一隻蟲。",
                "肚子圓圓的。",
                "等一下我要去睡。",
                "這顆好大一顆。",
                "嘴巴邊邊黏黏的。",
                "墊布今天是軟的。",
                "我吃到一個小泡泡。",
                "外面好像有風。",
                "嗝。",
                "吃飽了，想躺著。",
                "剛剛有一隻鳥飛過。",
            ]
        case .monday:
            return [
                "今天是星期一耶。",
                "星期一的地瓜也甜。",
                "星期一，我先吃了。",
                "星期一，先打個哈欠。",
                "星期一我都起得晚。",
                "聽說今天星期一。",
                "星期一的風涼涼的。",
            ]
        case .back:
            return [
                "你來了，我在這裡。",
                "我把墊布睡皺了。",
                "我撿了一片葉子給你。",
                "這顆我要慢慢吃。",
                "我把石頭排成一排了。",
                "我一直在看螞蟻搬家。",
                "你來了，地瓜也來了。",
                "花盆裡有蚯蚓，我沒吃。",
            ]
        case .learned:
            return [
                "你看，我會新的了。",
                "剛剛那個再一次。",
                "我自己練的。",
                "捏我一下，給你看。",
                "我學會了，厲害吧。",
                "這個我想了很久。",
                "等一下再做一次給你看。",
            ]
        case .nearGrow:
            return [
                "我的身體有點緊。",
                "好像快要變大了。",
                "墊布變小了。",
                "我今天覺得脹脹的。",
                "再吃幾顆我就變大。",
                "我有一點點長高。",
                "洞快要裝不下我了。",
                "我的影子變胖了。",
            ]
        case .hatched:
            return [
                "外面好亮。",
                "這是地瓜嗎？好吃。",
                "地瓜是你給我的嗎？",
                "蛋殼我可以留著嗎？",
                "我出來了。",
                "第一口是甜的。",
                "嗨。我剛出來。",
                "原來外面長這樣。",
            ]
        }
    }

    /// 每一隻自己的（只在 plain 用），講出牠的個性
    static func own(_ kind: SlimeKind) -> [String] {
        switch kind {
        case .honey:
            // 黏人
            return [
                "我可以靠著你嗎？",
                "吃的時候你要看我。",
                "我想黏在你手上。",
                "你的手暖暖的。",
                "我今天也跟著你。",
                "分你一口，只有一口。",
                "我睡覺也要靠著。",
            ]
        case .mint:
            // 坐不住
            return [
                "吃完我要跳三下。",
                "我剛剛繞了窗台一圈。",
                "我跳得比草還高。",
                "坐不住，我去跑了。",
                "今天的風很適合滾。",
                "我全身都想動。",
                "邊吃邊彈可以嗎？",
            ]
        case .taro:
            // 愛發呆
            return [
                "我剛剛在發呆。",
                "咦，我吃完了嗎？",
                "那片雲我看了很久。",
                "我在想……我忘了。",
                "嚼到一半停了一下。",
                "那隻螞蟻走去哪了？",
                "我想事情想到睡著。",
            ]
        case .peach:
            // 愛乾淨
            return [
                "我把窗台擦得亮亮的。",
                "吃完要擦嘴巴。",
                "掉下來的我都擦掉了。",
                "石頭我照大小排好。",
                "我今天洗過澡了。",
                "葉子要疊整齊才睡。",
                "我吃的時候沒弄髒。",
            ]
        case .xiancao:
            // 話很少
            return [
                "嗯。",
                "好吃。",
                "……嗯，吃了。",
                "我在聽風。",
                "這裡很安靜，我喜歡。",
                "我先閉一下眼睛。",
                "慢慢嚼。",
            ]
        case .diedou:
            // 愛問
            return [
                "地瓜為什麼是紫色的？",
                "雲是什麼味道？",
                "那個洞通到哪裡？",
                "我舔了石頭，鹹的。",
                "蟲蟲晚上睡哪裡？",
                "你手上是什麼？",
                "我想看窗戶外面。",
            ]
        case .qishui:
            // 急性子
            return [
                "我一口就吞了。",
                "嗝！太快了。",
                "我等不及要去玩。",
                "吃完了！我走了！",
                "我嚼兩下就沒了。",
                "咻，我已經吃完了。",
                "快快快，我要去滾。",
            ]
        case .buding:
            // 貪吃
            return [
                "這顆我吃得一點不剩。",
                "掉下來的我也吃掉。",
                "我夢到一大鍋地瓜。",
                "舔一舔還有味道。",
                "冰的溫的我都喜歡。",
                "我的肚子是甜的。",
                "最後一顆也是我的。",
            ]
        case .tangyuan:
            // 膽小
            return [
                "剛剛那是什麼聲音？",
                "我躲在你後面吃。",
                "那片葉子動了一下。",
                "蟲蟲走了我才出來。",
                "天黑我要靠牆睡。",
                "你先看一下外面。",
                "我小口小口吃。",
            ]
        case .zhennai:
            // 愛漂亮
            return [
                "我吃的樣子很帥吧。",
                "這個窗台我最圓。",
                "我今天特別亮。",
                "剛剛那一口很漂亮。",
                "我比昨天亮一點。",
                "我打嗝也很好聽。",
                "看我，這個角度。",
            ]
        }
    }

    /// 全部句子（測試、列文件用）：先共用的照情境，再每一隻自己的
    static var all: [String] {
        var out: [String] = []
        for s in SlimeSituation.allCases { out.append(contentsOf: shared(s)) }
        for k in SlimeKind.allCases { out.append(contentsOf: own(k)) }
        return out
    }
}

// MARK: - 怎麼挑

extension SlimeRule {
    /// 再幾顆內長大算「快長大了」
    static let nearGrowLeft = 3
    /// 上一顆隔幾天以上算「隔了一陣子才來」
    static let backDays = 2
    /// 上一顆是昨天：幾天裡大約一天留下痕跡
    static let traceEvery = 4

    /// 習慣編號加日期算出來的數。不用 hashValue（每次啟動都不一樣）；同一個習慣隔一天剛好加一
    static func seed(_ habitID: String, day: DayKey) -> Int {
        var h: Int = 7
        for u in habitID.unicodeScalars {
            h = (h &* 31 &+ Int(u.value)) % 1_000_003
        }
        return h + day.dayNumber
    }

    /// 把 seed 攪散成一個不是負的數（31 位元）。痕跡用：不然每四天剛好出現一次，太規律
    static func scramble(_ seed: Int) -> Int {
        // splitmix64 的收尾那三步
        let a: UInt64 = 0xBF58_476D_1CE4_E5B9
        let b: UInt64 = 0x94D0_49BB_1331_11EB
        var x: UInt64 = UInt64(truncatingIfNeeded: seed)
        x = (x ^ (x >> 30)) &* a
        x = (x ^ (x >> 27)) &* b
        x = x ^ (x >> 31)
        return Int(x >> 33)
    }

    /// 不會是負的餘數
    private static func pick(_ n: Int, of count: Int) -> Int {
        guard count > 0 else { return 0 }
        return ((n % count) + count) % count
    }

    /// 今天那一句。plain 是牠自己的和共用的輪著來；其他情境用共用的。seed 給 SlimeRule.seed(_:day:)
    static func line(kind: SlimeKind, situation: SlimeSituation, seed: Int) -> String {
        let common: [String] = SlimeLines.shared(situation)
        var pool: [String] = common
        var index: Int = seed
        if situation == .plain {
            let mine: [String] = SlimeLines.own(kind)
            let turn: Int = pick(seed, of: 2)
            // 隔一天換一邊；同一邊每兩天往下一句
            index = (seed - turn) / 2
            if turn == 0, !mine.isEmpty { pool = mine }
        }
        guard !pool.isEmpty else { return "" }
        return pool[pick(index, of: pool.count)]
    }

    /// 今天是哪一種情境。doneDays：這個習慣餵過的日子，由早到晚（Ledger.doneDays）。
    /// hatched、learned 要今天餵了才算；還是蛋（一顆都沒有）是 plain
    static func situation(doneDays: [DayKey], today: DayKey) -> SlimeSituation {
        let nodes: Int = doneDays.count
        guard nodes >= 1 else { return .plain }
        let fed: Bool = doneDays.contains(today)
        if fed, nodes == 1 { return .hatched }
        if fed, learned(at: nodes) != nil { return .learned }
        // 今天這一顆之前的上一顆
        if let prev: DayKey = doneDays.last(where: { $0 < today }),
           DayKey.days(from: prev, to: today) >= backDays { return .back }
        if let left: Int = nodesToNext(nodes: nodes), left <= nearGrowLeft { return .nearGrow }
        if today.weekday == 1 { return .monday }
        return .plain
    }

    /// 你不在的時候留下什麼。蛋沒有、今天餵了沒有；上一顆在兩天前或更早一定有；
    /// 上一顆是昨天，四天裡大約一天有。是哪一種也從 seed 算
    static func trace(doneDays: [DayKey], today: DayKey, seed: Int) -> SlimeTrace? {
        guard !doneDays.isEmpty, !doneDays.contains(today) else { return nil }
        guard let prev: DayKey = doneDays.last(where: { $0 < today }) else { return nil }
        let mixed: Int = scramble(seed)
        let gap: Int = DayKey.days(from: prev, to: today)
        if gap < backDays, pick(mixed, of: traceEvery) != 0 { return nil }
        let kinds: [SlimeTrace] = SlimeTrace.allCases
        return kinds[pick(mixed / traceEvery, of: kinds.count)]
    }
}

extension AppState {
    /// 這隻是哪一個角色：派過的用派的，還沒派的照類別（跟 slimeProfile 一樣）
    private func slimeKind(of h: Habit) -> SlimeKind {
        slimes.first(where: { $0.habit == h.id })?.kind ?? SlimeRule.kind(for: h)
    }

    /// 今天的情境。習慣不見了、收起來了是 plain
    func slimeSituation(_ habitID: String, today: DayKey) -> SlimeSituation {
        guard let h: Habit = slimeHabit(habitID) else { return .plain }
        let ledger: Ledger = slimeLedger(of: h, today: today)
        return SlimeRule.situation(doneDays: ledger.doneDays, today: today)
    }

    /// 牠今天講的那一句。今天餵了才有；蛋、還沒餵、習慣不見了都是 nil
    func slimeLine(_ habitID: String, today: DayKey) -> String? {
        guard let h: Habit = slimeHabit(habitID) else { return nil }
        let ledger: Ledger = slimeLedger(of: h, today: today)
        guard ledger.isDone(today) else { return nil }
        let situation: SlimeSituation = SlimeRule.situation(doneDays: ledger.doneDays, today: today)
        let text: String = SlimeRule.line(kind: slimeKind(of: h), situation: situation,
                                          seed: SlimeRule.seed(habitID, day: today))
        return text.isEmpty ? nil : text
    }

    /// 你不在的時候留下的小東西。蛋、今天餵了、畢業了都沒有
    func slimeTrace(_ habitID: String, today: DayKey) -> SlimeTrace? {
        guard let h: Habit = slimeHabit(habitID) else { return nil }
        guard !basket.contains(where: { $0.habit == habitID }) else { return nil }
        let ledger: Ledger = slimeLedger(of: h, today: today)
        return SlimeRule.trace(doneDays: ledger.doneDays, today: today, seed: SlimeRule.seed(habitID, day: today))
    }
}
