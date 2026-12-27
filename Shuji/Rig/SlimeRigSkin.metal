#include <metal_stdlib>
using namespace metal;

// 窗台那隻被捏的時候怎麼畫（SlimeRigSkin.swift）：把牠平常那張圖貼在物理的三角網格上，網格怎麼變形圖就怎麼變形。
// 每個頂點四個數：畫在哪（x、y，已經換成 -1 到 1）、拿圖的哪裡（u、v，0 到 1）。

struct RigSkinOut {
    float4 position [[position]];
    float2 uv;
};

vertex RigSkinOut rigSkinVertex(uint vid [[vertex_id]], const device float4 *verts [[buffer(0)]]) {
    RigSkinOut out;
    float4 v = verts[vid];
    out.position = float4(v.x, v.y, 0.0, 1.0);
    out.uv = v.zw;
    return out;
}

// 圖是預乘過透明度的，直接回傳；混色在 pipeline 設成 one、oneMinusSourceAlpha
fragment float4 rigSkinFragment(RigSkinOut in [[stage_in]], texture2d<float> art [[texture(0)]], sampler smp [[sampler(0)]]) {
    return art.sample(smp, in.uv);
}
