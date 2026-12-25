#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// 手指按的那一塊凹下去（SlimeSoftView.swift 的 SlimeDentFX 用 distortionEffect 套）。
// 回傳這一點要去拿哪裡的顏色：離手指越近，拿越外面的，看起來就是附近的往手指吸進去。
// center 手指在哪（點）、radius 那一圈多大、pull 吸多少（0 就不動）
[[ stitchable ]] float2 slimeDent(float2 position, float2 center, float radius, float pull) {
    float2 away = position - center;
    float d = length(away);
    if (radius <= 0.0 || d >= radius) {
        return position;
    }
    float fall = 1.0 - d / radius;
    return position + away * (pull * fall * fall);
}
