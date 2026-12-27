import UIKit
import VeggieKit

/// 原型只能用 Safari 的開關觸覺做一種震動；原生版分三種。
enum Haptic {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()
    private static let selection = UISelectionFeedbackGenerator()

    /// 換分頁、選分數。一般按鈕不震，震動留給有意義的時刻
    static func select() {
        guard VeggieHaptics.isEnabled else { return }
        selection.selectionChanged()
    }

    /// 移除、撤銷、清除
    static func remove() {
        guard VeggieHaptics.isEnabled else { return }
        light.impactOccurred()
    }

    /// 出錯（讀不出來、AI 沒回來）。畫面上一定同時有一句怎麼辦
    static func error() {
        guard VeggieHaptics.isEnabled else { return }
        notify.notificationOccurred(.error)
    }

    /// 開始按住：先把馬達叫醒，本身不震（震的是下面三段）
    static func prepareHold() {
        guard VeggieHaptics.isEnabled else { return }
        light.prepare()
        medium.prepare()
        heavy.prepare()
    }

    /// 按住分三段，越來越強（手感第 1 點，2026-12-20）。第 3 下是按滿、記了一節，最飽
    static func holdBeat(_ stage: Int) {
        guard VeggieHaptics.isEnabled else { return }
        switch stage {
        case 1:
            light.impactOccurred(intensity: 0.6)
            medium.prepare()
        case 2:
            medium.impactOccurred(intensity: 0.8)
            heavy.prepare()
        default:
            heavy.impactOccurred(intensity: 1.0)
        }
    }

    /// 拔地瓜拔出來那一下
    static func pull() {
        guard VeggieHaptics.isEnabled else { return }
        heavy.impactOccurred(intensity: 1.0)
    }

    /// 開始四問拉到量表兩端
    static func edge() {
        guard VeggieHaptics.isEnabled else { return }
        light.impactOccurred(intensity: 0.7)
    }

    /// 苗圃按住史萊姆、捏下去那一下。拖的過程不再震
    static func squeeze() {
        guard VeggieHaptics.isEnabled else { return }
        light.impactOccurred(intensity: 0.7)
    }

    /// 從窗台被拎起來那一下（落地用下面的 bump）
    static func unstick() {
        guard VeggieHaptics.isEnabled else { return }
        light.impactOccurred(intensity: 0.6)
    }

    /// 彈出窗外：拉到會飛了、拉滿了，各一下
    static func pullTick(full: Bool) {
        guard VeggieHaptics.isEnabled else { return }
        if full { rigid.impactOccurred(intensity: 0.7) } else { light.impactOccurred(intensity: 0.5) }
        medium.prepare()
    }

    /// 放手飛出去
    static func fling(_ force: Double) {
        guard VeggieHaptics.isEnabled else { return }
        medium.impactOccurred(intensity: 0.6 + 0.4 * min(1, max(0, force)))
        light.prepare()
    }

    /// 撞到、落地，越後面越輕
    static func bump(_ power: Double) {
        guard VeggieHaptics.isEnabled else { return }
        light.impactOccurred(intensity: 0.3 + 0.7 * min(1, max(0, power)))
    }

    /// 窗台那隻接了捏捏史萊姆的物理（Rig/SlimeRigHost.swift）：拉長、搓、快斷了那種細細的一下，力道 0 到 1
    static func grain(_ power: Double) {
        guard VeggieHaptics.isEnabled else { return }
        light.impactOccurred(intensity: 0.15 + 0.6 * min(1, max(0, power)))
    }

    /// 成就貼紙貼上去那一下
    static func thunk() {
        guard VeggieHaptics.isEnabled else { return }
        rigid.impactOccurred(intensity: 1.0)
    }

    /// 種下去。回來開花不另外震：記一節那一下已經震過了
    static func bloom() {
        guard VeggieHaptics.isEnabled else { return }
        notify.notificationOccurred(.success)
    }
}
