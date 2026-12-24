import Foundation

// AI 任務的輸入與輸出（任務 8 在 PlanModels、任務 9 在 WeekReview），欄位名跟 server/src/tasks.ts 一字不差（snake_case）。
// 輸出裡「有時候沒有」的欄位伺服器一律給 null，這裡用 Optional 接。

enum AITask: Int {
    case plant = 1      // 種下去助手（免費）
    case obstacle = 2   // 障礙版與旅行版（免費）
    case rival = 3      // 對手偵測（免費）
    case diagnose = 4   // 三問診斷（免費）
    case weekly = 5     // 週回顧建議（完整版）
    case audit = 6      // 季稽核（完整版）
    // 7 是舊的對話引導，app 不用了（2026-11-25 換成 8），號碼留著
    case plan = 8       // 規劃習慣：首次設定、重新規劃、排隊（免費）
    case weekReview = 9 // 每週看紀錄（免費）

    var paid: Bool { self == .weekly || self == .audit }
}

/// 伺服器回的欄位代碼 → 設定頁哪一格。obstacle 跟 backup 在原生版是同一格「不順的時候」。
enum HabitField: String, Codable {
    case trigger, floor, backup, obstacle, travelFloor

    var label: String {
        switch self {
        case .trigger: return "如果（前面那件事）"
        case .floor: return "我就（最小的一步）"
        case .backup, .obstacle: return "做不到的時候"
        case .travelFloor: return "出遠門時最小的一步"
        }
    }

    func apply(_ text: String, to h: inout Habit) {
        switch self {
        case .trigger: h.trigger = text
        case .floor: h.floor = text
        case .backup, .obstacle: h.backup = text
        case .travelFloor: h.travelFloor = text
        }
    }
}

// MARK: 輸入

struct PlantInput: Encodable {
    var goal: String
    var queue: [String]
}

struct ObstacleInput: Encodable {
    var trigger: String
    var floor: String
    var interruptions: String
    var travels: Bool
}

struct RivalInput: Encodable {
    var trigger: String
    var floor: String
    var rival: String
    var feel: String
}

struct DiagnoseInput: Encodable {
    struct Answers: Encodable {
        var q1_trigger_appeared: String
        var q2_floor_too_big: String
        var q3_rival: String
    }
    var trigger: String
    var floor: String
    var answers: Answers
    var gap_days: Int
}

// 任務 5 週回顧建議的輸入輸出拿掉了：週回顧改由程式寫（.analytics/00）。伺服器的任務 5 留著不動。

struct AuditInput: Encodable {
    struct Quarter: Encodable {
        var done_rate: Double
        var weekly_avg: [Double]
        var leaves: Int
        var returns: Int
    }
    struct User: Encodable {
        var satisfied: String
        var context_change: String
    }
    var floor: String
    var trigger: String
    var why: String
    var status: String
    var quarter: Quarter
    var user: User
}

// MARK: 輸出

struct PlantOutput: Decodable {
    var type: String          // ok | needs_rewrite | too_rare | unfit
    var floors: [String]
    var triggers: [String]
    var example: String
    var note: String
    var message: String?
}

struct ObstacleOutput: Decodable {
    struct Pair: Decodable { var `if`: String; var then: String }
    struct Travel: Decodable { var portable: Bool; var floor: String; var alt: String }
    var type: String
    var obstacles: [Pair]
    var backup: String?
    var travel: Travel?
    var note: String
}

struct RivalOutput: Decodable {
    var type: String
    var rival_type: String?
    var block: String
    var clear: String
    var note: String

    var rivalLabel: String {
        switch rival_type {
        case "temptation": return "很想要：忍不住想去碰"
        case "autopilot": return "手自己動：不知不覺就在做了"
        case "internal": return "心裡的感覺：緊張、無聊或很累"
        case "social": return "人或場合"
        default: return "會跟它搶的"
        }
    }
}

struct DiagnoseOutput: Decodable {
    var type: String
    var layer: Int
    var field: HabitField?
    var suggestion: String
    var why: String
    var closing: String
}

struct AuditOutput: Decodable {
    var type: String
    var path: String          // keep | scale | relocate | retire
    var change: String
    var why: String
    var warn: String

    var pathLabel: String {
        switch path {
        case "keep": return "照舊"
        case "scale": return "多做一點"
        case "relocate": return "換個時候或地方做"
        case "retire": return "先不做了"
        default: return path
        }
    }
}

/// 任何任務都可能回 unfit：只讀 type 與 category
struct UnfitProbe: Decodable {
    var type: String
    var category: String?
}
