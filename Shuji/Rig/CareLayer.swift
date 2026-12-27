import Foundation

/// 捏捏史萊姆的養成層（餵食、洗澡、哄睡）習慣史萊姆沒有。
/// SlimeRig.swift 是整檔搬來的，裡面留著養成層的接點，這裡給一個什麼都不做的空殼讓它編得過；rig.care 永遠是 nil
final class CareLayer {
    private(set) var hk = 0.0
    private(set) var bulgeT = -9.0
    private(set) var shakeT = -9.0
    private(set) var yawn = 0.0
    private(set) var abed = false
    private(set) var sick = 0.0
    private(set) var look: (x: Double, y: Double)?
    private(set) var stare = 0.0
    private(set) var smileT = -9.0

    func down(_ rig: SlimeRig, id: ObjectIdentifier, x: Double, y: Double, sx: Double, sy: Double) -> Bool { false }
    func release(_ rig: SlimeRig, id: ObjectIdentifier, vx: Double, vy: Double) {}
    func step(_ rig: SlimeRig, dt: Double) {}
    func woke() {}
}
