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

// 手指按下去的凹（2026-12-28）。每個凹四個數：中心 x、y 和半徑（都是畫面的 pixel，原點在左上角）、深度 0 到 1。
// 一定是 8 個（SlimeRigTune.dentMost），沒用到的半徑給 0。SlimeRigSkin.swift 傳進來的是 8 個 SIMD4<Float>，一共 128 bytes，
// 跟這個 struct 一樣大、一樣排法（float4 是 16 bytes、對齊 16）
struct RigSkinDents {
    float4 dent[8];
};

// 圖是預乘過透明度的；混色在 pipeline 設成 one、oneMinusSourceAlpha。
// 凹只改明暗、不改透明度：光從左上來（捏捏史萊姆 SlimeView 的凹痕同一個方向），凹裡面靠左上的那面背光變暗、靠右下的那面迎光變亮，中間再暗一點點
fragment float4 rigSkinFragment(RigSkinOut in [[stage_in]], texture2d<float> art [[texture(0)]], sampler smp [[sampler(0)]],
                                constant RigSkinDents &dents [[buffer(0)]]) {
    float4 c = art.sample(smp, in.uv);
    float2 toLight = float2(-0.64, -0.77);
    float lit = 0.0;
    for (int i = 0; i < 8; i++) {
        float4 d = dents.dent[i];
        if (d.z < 0.5) {
            continue;
        }
        float2 v = (in.position.xy - d.xy) / d.z;
        float q = dot(v, v);
        if (q >= 1.0) {
            continue;
        }
        float len = sqrt(q);
        // 凹的剖面是 (1 - q)²：中間最深；斜面最陡的地方在半徑的六成左右（wall 在那裡大約是 1）
        float bowl = (1.0 - q) * (1.0 - q);
        float wall = 2.6 * len * (1.0 - q);
        float side = len > 0.0001 ? dot(v / len, toLight) : 0.0;
        lit += d.w * (-0.22 * side * wall - 0.06 * bowl);
    }
    lit = clamp(lit, -0.35, 0.25);
    float3 dark = c.rgb * (1.0 + min(lit, 0.0));
    float3 rgb = dark + (float3(c.a, c.a, c.a) - dark) * max(lit, 0.0);
    return float4(rgb, c.a);
}
