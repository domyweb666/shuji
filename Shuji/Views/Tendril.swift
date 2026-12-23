import SwiftUI

/// 從指尖長出來的那條藤（手感第 2 點，2026-12-20）的曲線算式。座標原點在地瓜中心，單位是點。
/// 2026-12-23 介面重新規劃後藤不畫了：畫布（TendrilCanvas）、畫藤和葉的那一段、量手指位置的幾個型別都拿掉，
/// 只留這條曲線（ShujiTests/FeelTests.swift 還在測）。
enum Tendril {
    /// 曲線上 u（0 是手指、1 是那一節）的位置：先往上，再從右邊彎回來接上
    static func point(_ u: Double, from a: CGPoint, to b: CGPoint) -> CGPoint {
        let rise = Double(a.y - b.y)
        let c1 = CGPoint(x: Double(a.x) + 24, y: Double(a.y) - rise * 0.45)
        let c2 = CGPoint(x: Double(b.x) + 52, y: Double(b.y) + rise * 0.25)
        let v = 1 - u
        let w0 = v * v * v
        let w1 = 3 * v * v * u
        let w2 = 3 * v * u * u
        let w3 = u * u * u
        let x = w0 * Double(a.x) + w1 * Double(c1.x) + w2 * Double(c2.x) + w3 * Double(b.x)
        let y = w0 * Double(a.y) + w1 * Double(c1.y) + w2 * Double(c2.y) + w3 * Double(b.y)
        return CGPoint(x: x, y: y)
    }
}
