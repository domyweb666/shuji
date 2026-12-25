import Foundation

// 卡住時的三問（docs/完整版-文字草稿.md 第二節）：三題各 4 個選項，一個選項對一句建議，一共 12 句。
// 全部寫死在這裡，不連網。畫面在 Views/StuckCheckSheet.swift（DiagnoseSheet）。

enum StuckCheck {
    /// 一個選項和選了它之後給的那一句
    struct Choice: Equatable, Identifiable {
        var text: String
        var advice: String
        var id: String { text }
    }

    struct Question: Equatable, Identifiable {
        var id: Int
        var title: String
        var choices: [Choice]
    }

    /// 選完之後的一句：哪一題、選了什麼、建議
    struct Advice: Equatable, Identifiable {
        var question: Int
        var title: String
        var picked: String
        var text: String
        var id: Int { question }
    }

    static let questions: [Question] = [
        Question(id: 1, title: "時機有出現嗎？", choices: [
            Choice(text: "有，每天都有", advice: "時機沒問題，留著。"),
            Choice(text: "放假那幾天沒有", advice: "放假那幾天換一個時機，挑放假也會做的事，像刷完牙。"),
            Choice(text: "有出現，但常常忘了", advice: "把要用的東西放在那個地方，一看到就想起來，像把書放在枕頭上。"),
            Choice(text: "很少出現", advice: "換成每天一定會做的事，像刷完牙、晚餐吃完、躺上床。"),
        ]),
        Question(id: 2, title: "最小一步太大嗎？", choices: [
            Choice(text: "不會，很小", advice: "大小剛好，留著。"),
            Choice(text: "累的日子做不到", advice: "縮到最累那天也做得到，像「讀一頁書」改成「把書翻開」。"),
            Choice(text: "要先準備東西，很麻煩", advice: "前一晚把東西擺好，到時候只剩一個動作。"),
            Choice(text: "太大了", advice: "砍一半，再砍一半，縮到兩分鐘內做得完。"),
        ]),
        Question(id: 3, title: "旁邊有更近的東西搶走了嗎？", choices: [
            Choice(text: "沒有", advice: "旁邊沒有東西搶，這裡不用改。"),
            Choice(text: "手機", advice: "做之前把手機放到另一個房間，做完再去拿。"),
            Choice(text: "想睡、很累", advice: "把時機往前搬到還有精神的時候，像晚餐吃完。"),
            Choice(text: "別的事先插進來", advice: "改接在一天裡比較早的事後面，像起床喝完第一杯水。"),
        ]),
    ]

    /// 這一題選了這個選項，對到哪一句。題號或選項對不到是 nil
    static func advice(question: Int, picked: String) -> String? {
        questions.first { $0.id == question }?.choices.first { $0.text == picked }?.advice
    }

    /// 三題都選了沒
    static func complete(_ picks: [Int: String]) -> Bool {
        questions.allSatisfy { q in advice(question: q.id, picked: picks[q.id] ?? "") != nil }
    }

    /// 每一題選的那個選項對應的那一句，照題目順序。還沒選的那一題不出
    static func result(_ picks: [Int: String]) -> [Advice] {
        questions.compactMap { q in
            guard let picked = picks[q.id], let text = advice(question: q.id, picked: picked) else { return nil }
            return Advice(question: q.id, title: q.title, picked: picked, text: text)
        }
    }
}
