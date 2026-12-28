import Metal
import QuartzCore
import UIKit

// 窗台那隻被捏的時候怎麼畫：牠平常那張圖貼在物理的三角網格上（SlimeRigSkin.metal）。
// Metal 的寫法照捏捏史萊姆的 JellySkin.swift（那邊編過、真機跑過）。

/// 牠平常那張圖，還有從圖量出來的外形
struct SlimeRigArt {
    /// 預乘過的 BGRA，第 0 列是圖的最上面
    let pixels: [UInt8]
    let wide: Int
    let tall: Int
    /// 一點幾個 pixel
    let scale: Double
    /// 外形：一圈半徑（R 的倍數）
    let shape: [Double]
    /// R（點）
    let radius: Double
    /// 那一圈的圓心、外框、身體最低的地方（點，原點在圖的左上角）
    let centre: CGPoint
    let box: CGRect
    let bottom: Double

    /// 圖多大（點）
    var size: CGSize { CGSize(width: Double(wide) / scale, height: Double(tall) / scale) }

    /// 讀一張圖。scale 是一點幾個 pixel。圖是空的、太小就是 nil。measure 給 false 就只讀像素、不量外形（被捏著的那張臉）
    static func make(_ image: CGImage, scale: Double, measure: Bool = true) -> SlimeRigArt? {
        let w: Int = image.width
        let h: Int = image.height
        guard w > 8, h > 8, scale > 0 else { return nil }
        let info: UInt32 = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: info),
              let data = ctx.data else { return nil }
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let count: Int = w * h * 4
        let bytes: [UInt8] = Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: count))
        if !measure {
            return SlimeRigArt(pixels: bytes, wide: w, tall: h, scale: scale, shape: [], radius: 0,
                               centre: CGPoint.zero, box: CGRect.zero, bottom: 0)
        }
        var alpha: [UInt8] = [UInt8](repeating: 0, count: w * h)
        for i in 0..<(w * h) { alpha[i] = bytes[i * 4 + 3] }
        guard let mid = SlimeRigMath.centre(alpha: alpha, wide: w, tall: h) else { return nil }
        let raw: [Double] = SlimeRigMath.profile(alpha: alpha, wide: w, tall: h, cx: mid.x, cy: mid.y, rays: SlimeRigTune.rays)
        let ring: [Double] = SlimeRigMath.smooth(raw, span: SlimeRigTune.smoothSpan).map { $0 / scale }
        let r: Double = SlimeRigMath.radius(ring)
        guard r > 4 else { return nil }
        // 太凹、太尖的方向收進上下限裡，物理才建得起來
        let shape: [Double] = ring.map { min(SlimeRigTune.shapeMost, max(SlimeRigTune.shapeLeast, $0 / r)) }
        let b = SlimeRigMath.box(shape.map { $0 * r })
        let cx: Double = mid.x / scale
        let cy: Double = mid.y / scale
        return SlimeRigArt(pixels: bytes, wide: w, tall: h, scale: scale,
                           shape: shape, radius: r,
                           centre: CGPoint(x: cx, y: cy),
                           box: CGRect(x: cx + b.minX, y: cy + b.minY, width: b.maxX - b.minX, height: b.maxY - b.minY),
                           bottom: cy + b.maxY)
    }
}

/// 畫網格的那一層。這台手機不能用 Metal 就建不起來（init 回 nil），外面改成不接物理
final class SlimeRigSkin {
    let layer = CAMetalLayer()
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let sampler: MTLSamplerState
    /// 兩張圖：平常的臉、被捏著的臉
    private var textures: [MTLTexture?] = [nil, nil]

    init?() {
        guard let dev = MTLCreateSystemDefaultDevice(), let q = dev.makeCommandQueue(), let lib = dev.makeDefaultLibrary(),
              let vs = lib.makeFunction(name: "rigSkinVertex"), let fs = lib.makeFunction(name: "rigSkinFragment") else { return nil }
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = vs
        d.fragmentFunction = fs
        d.colorAttachments[0].pixelFormat = .bgra8Unorm
        d.colorAttachments[0].isBlendingEnabled = true
        d.colorAttachments[0].rgbBlendOperation = .add
        d.colorAttachments[0].alphaBlendOperation = .add
        d.colorAttachments[0].sourceRGBBlendFactor = .one
        d.colorAttachments[0].sourceAlphaBlendFactor = .one
        d.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        d.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let p = try? dev.makeRenderPipelineState(descriptor: d) else { return nil }
        let sd = MTLSamplerDescriptor()
        sd.minFilter = .linear
        sd.magFilter = .linear
        sd.sAddressMode = .clampToEdge
        sd.tAddressMode = .clampToEdge
        guard let sm = dev.makeSamplerState(descriptor: sd) else { return nil }
        device = dev
        queue = q
        pipeline = p
        sampler = sm
        layer.device = dev
        layer.pixelFormat = .bgra8Unorm
        layer.isOpaque = false
        layer.framebufferOnly = true
        // 跟旁邊的 Core Animation 圖層同一格出來
        layer.presentsWithTransaction = true
    }

    func resize(width: Double, height: Double, scale: CGFloat) {
        guard width > 0, height > 0 else { return }
        layer.contentsScale = scale
        layer.drawableSize = CGSize(width: CGFloat(width) * scale, height: CGFloat(height) * scale)
    }

    /// 換圖。slot 0 是平常的臉、1 是被捏著的臉；給 nil 就是沒有那一張
    func setArt(_ art: SlimeRigArt?, slot: Int) {
        guard slot >= 0, slot < textures.count else { return }
        guard let art else {
            textures[slot] = nil
            return
        }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: art.wide, height: art.tall, mipmapped: false)
        d.usage = [.shaderRead]
        d.storageMode = .shared
        guard let tx = device.makeTexture(descriptor: d) else {
            textures[slot] = nil
            return
        }
        art.pixels.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            guard let base = raw.baseAddress else { return }
            tx.replace(region: MTLRegionMake2D(0, 0, art.wide, art.tall), mipmapLevel: 0, withBytes: base, bytesPerRow: art.wide * 4)
        }
        textures[slot] = tx
    }

    var hasArt: Bool { textures[0] != nil }

    /// 畫一格。verts 每個頂點是（x、y、u、v），x、y 已經是 -1 到 1；index 三個一組。空的就是清成透明。
    /// dents：手指按下去的凹，每個是（中心 x、y、半徑、深度 0 到 1），前三個是這一層的點（原點左上角）；最多畫 SlimeRigTune.dentMost 個
    func draw(verts: [SIMD4<Float>], index: [UInt16], slot: Int, dents: [SIMD4<Float>] = []) {
        guard let drawable = layer.nextDrawable(), let cmd = queue.makeCommandBuffer() else { return }
        let picked: MTLTexture? = (slot >= 0 && slot < textures.count ? textures[slot] : nil) ?? textures[0]
        let rp = MTLRenderPassDescriptor()
        rp.colorAttachments[0].texture = drawable.texture
        rp.colorAttachments[0].loadAction = .clear
        rp.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        rp.colorAttachments[0].storeAction = .store
        var ready: Bool = false
        if let picked, !verts.isEmpty, index.count >= 3 {
            // 每格各用一塊新的緩衝：上一格的可能還在被讀，資料只有幾 KB
            let vb: MTLBuffer? = verts.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> MTLBuffer? in
                guard let base = raw.baseAddress, raw.count > 0 else { return nil }
                return device.makeBuffer(bytes: base, length: raw.count, options: .storageModeShared)
            }
            let ib: MTLBuffer? = index.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> MTLBuffer? in
                guard let base = raw.baseAddress, raw.count > 0 else { return nil }
                return device.makeBuffer(bytes: base, length: raw.count, options: .storageModeShared)
            }
            // 凹：固定 dentMost 個 float4（著色器的 RigSkinDents），點換成 pixel，沒用到的半徑是 0
            let px: Float = Float(layer.contentsScale)
            var bowl: [SIMD4<Float>] = [SIMD4<Float>](repeating: SIMD4<Float>(0, 0, 0, 0), count: SlimeRigTune.dentMost)
            for (i, d) in dents.prefix(SlimeRigTune.dentMost).enumerated() {
                bowl[i] = SIMD4<Float>(d.x * px, d.y * px, d.z * px, d.w)
            }
            if let vb, let ib, let enc = cmd.makeRenderCommandEncoder(descriptor: rp) {
                enc.setRenderPipelineState(pipeline)
                enc.setVertexBuffer(vb, offset: 0, index: 0)
                bowl.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                    if let base = raw.baseAddress { enc.setFragmentBytes(base, length: raw.count, index: 0) }
                }
                enc.setFragmentTexture(picked, index: 0)
                enc.setFragmentSamplerState(sampler, index: 0)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: index.count, indexType: .uint16, indexBuffer: ib, indexBufferOffset: 0)
                enc.endEncoding()
                ready = true
            }
        }
        if !ready, let enc = cmd.makeRenderCommandEncoder(descriptor: rp) {
            // 沒東西可畫：清成透明
            enc.endEncoding()
        }
        cmd.commit()
        cmd.waitUntilScheduled()
        drawable.present()
    }
}
