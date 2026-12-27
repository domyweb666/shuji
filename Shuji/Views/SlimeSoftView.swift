import SwiftUI

// 一碰就陷、可以拎（2026-12-25）的畫面這一半：手指凹下去那一塊、捏著的時候鎖捲動、截圖用的開關。
// 身體怎麼動在 Core/SlimeSoft.swift；手勢在 SlimeArt.swift 的 SlimeSqueeze。

/// 畫面這邊要調的值
enum SlimeSoftTune {
    /// 手指那一塊凹下去用不用 shader（SlimeDent.metal）。雲端編不過就改 false，其他照舊
    static let dentShader: Bool = true
    /// 凹的那一圈多大（身體寬的倍數）、往裡吸多少
    static let dentRadius: CGFloat = 0.3
    static let dentPull: CGFloat = 1.1
    /// 套 shader 前四周多留多少（位子寬的倍數）。跟 SlimeFigure 畫配件那張畫布留的一樣，草帽才不會被切
    static let dentPad: CGFloat = 0.5
    /// 多久算一格
    static let frame: Double = 1.0 / 60
    /// 點一下：手指走不到這麼遠、按不到這麼久
    static let tapTravel: CGFloat = 8
    static let tapSeconds: Double = 0.25
    /// 啵、落地的聲音與震動最少隔多久
    static let fxGap: Double = 0.6
    /// 接物理那條路（Rig/SlimeRigHost.swift）把牠拍成圖，一點最多幾個 pixel（再多只是吃記憶體）。
    /// 2026-12-27 從 2 改 3：3x 的手機上圖比螢幕粗，一捏下去換成圖的那一格花和眼睛會糊一下
    static let shotScale: CGFloat = 3
}

/// 手指正按在牠身上：從哪開始、拖了多少、最遠走到多遠、幾時按下去的、那時牠的位子在螢幕哪裡
struct SlimeTouch: Equatable {
    var start: CGPoint
    var move: CGSize
    var far: CGFloat
    var began: Date
    var frame: CGRect
}

/// 有沒有手指正捏著牠。捏著的時候左右翻頁、上下捲都先鎖住（RootView、TodayView）
@Observable
final class SlimeHold {
    static let shared = SlimeHold()
    var held: Bool = false

    private init() {}
}

/// 捏著牠的時候這個捲動先不動。also：另外還要鎖住的時候（RootView：便條大卡或抽屜開著）
struct SlimeHoldLock: ViewModifier {
    var also: Bool = false

    func body(content: Content) -> some View {
        content.scrollDisabled(SlimeHold.shared.held || also)
    }
}

/// 手指按的那一塊凹下去：附近的畫面往手指吸。深度是 0 就不套，畫面跟原本一樣
struct SlimeDentFX: ViewModifier {
    /// 凹在位子的哪裡（點，原點在位子左上角）
    var spot: CGPoint
    /// 那一圈的半徑（點）
    var radius: CGFloat
    /// 多深，0 到 1
    var depth: CGFloat
    /// 四周多留多少（點）
    var pad: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if SlimeSoftTune.dentShader {
            let on: Bool = depth > 0.001 && radius > 1
            content
                .padding(pad)
                .distortionEffect(shader, maxSampleOffset: CGSize(width: radius, height: radius), isEnabled: on)
                .padding(-pad)
        } else {
            content
        }
    }

    private var shader: Shader {
        let center: CGPoint = CGPoint(x: spot.x + pad, y: spot.y + pad)
        let pull: CGFloat = max(0, min(1, depth)) * SlimeSoftTune.dentPull
        return Shader(function: ShaderFunction(library: ShaderLibrary.default, name: "slimeDent"),
                      arguments: [Shader.Argument.float2(center),
                                  Shader.Argument.float(max(1, radius)),
                                  Shader.Argument.float(pull)])
    }
}

// MARK: 截圖用

private struct SlimeSoftShotKey: EnvironmentKey {
    static let defaultValue: SlimeSoft.Sample? = nil
}

extension EnvironmentValues {
    /// 截圖用：窗台那隻固定畫成被按著、或拎在半空
    var slimeSoftShot: SlimeSoft.Sample? {
        get { self[SlimeSoftShotKey.self] }
        set { self[SlimeSoftShotKey.self] = newValue }
    }
}
