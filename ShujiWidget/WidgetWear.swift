import SwiftUI

// 小工具上牠戴的（docs/完整版買斷-規格.md 第 4 項）。圖在 ShujiWidget/Assets.xcassets/Outfit，跟 app 那份是同一批
// （.uiux/外觀與佈置-2026-12-25/穿戴.py 一次寫兩邊）。
// ⚠️ 擺法照抄 Shuji/Views/SlimeArt.swift 的 SlimeDraw.details()，頭頂的表照抄 SlimeShape 的 head、headTurn；那邊改了這裡要跟著改。
// 小工具不畫地點配件和草帽，所以這裡只有：臉上的、帽子、頭上的小東西（有帽子就別在帽子左邊）。
// 只有輪廓的模式（鎖定畫面、待機夜間、著色的主畫面）不畫穿戴。

/// 要畫的三張圖（圖名）。app 寫快照時已經看過完整版、挑好深色身體用的淺色版；沒戴是 nil
struct WidgetWear: Equatable {
    var hat: String? = nil
    var head: String? = nil
    var face: String? = nil

    var isEmpty: Bool { hat == nil && head == nil && face == nil }
    /// 頭上有東西：會高出牠的圖，畫的時候整隻縮一點才不會被小工具的邊切掉
    var onTop: Bool { hat != nil || head != nil }

    /// 收掉的那幾件的圖名（同 Wardrobe.retiredIDs，2026-12-28）。app 寫新快照時已經不會給這幾張；
    /// 這裡再擋一次，是給更新後還沒開過 app 的舊快照
    static let retired: Set<String> = ["Outfit-hat-party", "Outfit-head-bow", "Outfit-head-crown", "Outfit-head-cherry"]

    /// 快照給的圖名能不能畫：收掉的當成沒戴
    static func live(_ name: String?) -> String? {
        guard let name else { return nil }
        return retired.contains(name) ? nil : name
    }

    /// 頭頂在哪（圖寬、圖高的比例）、歪幾度。照抄 SlimeShape
    static let heads: [String: [Double]] = [
        "honey": [0.60, 0.035, 0], "mint": [0.44, 0.035, 0], "taro": [0.40, 0.035, 0], "peach": [0.41, 0.04, 0],
        "xiancao": [0.46, 0.14, -3], "tangyuan": [0.33, 0.04, 4], "diedou": [0.60, 0.035, 0], "qishui": [0.42, 0.035, 0],
        "buding": [0.50, 0.04, 0], "zhennai": [0.36, 0.04, 4],
    ]
    /// 圖的畫布一邊幾個單位、臉上的圖照多少眼距畫的（同 Wardrobe.canvas、Wardrobe.faceGap）
    static let canvas: Double = 80
    static let faceGap: Double = 24.5

    /// 座標單位是身體寬的 1/100，原點在身體那張圖的左上角
    func draw(_ gc: GraphicsContext, kind: String, shape: WidgetSlimeShape) {
        let h: Double = shape.ratio * 100
        if let face, shape.eyes.count >= 2 {
            let ax: Double = Double(shape.eyes[0].x) * 100
            let ay: Double = Double(shape.eyes[0].y) * h
            let bx: Double = Double(shape.eyes[1].x) * 100
            let by: Double = Double(shape.eyes[1].y) * h
            let gap: Double = ((bx - ax) * (bx - ax) + (by - ay) * (by - ay)).squareRoot()
            let k: CGFloat = CGFloat(gap / WidgetWear.faceGap)
            var g: GraphicsContext = gc
            g.translateBy(x: CGFloat((ax + bx) / 2), y: CGFloat((ay + by) / 2))
            g.rotate(by: .radians(atan2(by - ay, bx - ax)))
            g.scaleBy(x: k, y: k)
            WidgetWear.image(g, face)
        }
        guard let at: [Double] = WidgetWear.heads[kind], at.count == 3 else { return }
        var top: GraphicsContext = gc
        top.translateBy(x: CGFloat(at[0] * 100), y: CGFloat(at[1] * h + 1.2))
        top.rotate(by: .degrees(at[2]))
        guard let hat else {
            if let head { WidgetWear.image(top, head) }
            return
        }
        top.translateBy(x: 0, y: 2.4)
        top.rotate(by: .radians(-0.07))
        WidgetWear.image(top, hat)
        if let head {
            var pin: GraphicsContext = top
            pin.translateBy(x: -12.5, y: -8)
            pin.rotate(by: .degrees(-18))
            pin.scaleBy(x: 0.72, y: 0.72)
            WidgetWear.image(pin, head)
        }
    }

    private static func image(_ gc: GraphicsContext, _ name: String) {
        let side: Double = canvas
        gc.draw(Image(name), in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
    }
}

/// 疊在牠身上的那一層。畫布四周多留半個身體寬，帽子才不會被切掉
struct WidgetWearLayer: View {
    var wear: WidgetWear
    var kind: String
    var shape: WidgetSlimeShape

    var body: some View {
        GeometryReader { geo in
            let width: CGFloat = geo.size.width
            let pad: CGFloat = width * 0.5
            Canvas { ctx, _ in
                var g: GraphicsContext = ctx
                g.translateBy(x: pad, y: pad)
                g.scaleBy(x: width / 100, y: width / 100)
                wear.draw(g, kind: kind, shape: shape)
            }
            .padding(-pad)
        }
        .allowsHitTesting(false)
    }
}
