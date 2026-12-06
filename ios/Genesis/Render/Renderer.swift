import MetalKit
import QuartzCore

/// Matches `Uniforms` in Shaders.metal (48 bytes).
struct Uniforms {
    var viewSize: SIMD2<Float>
    var camCenter: SIMD2<Float>
    var worldSize: SIMD2<Float>
    var scale: Float
    var time: Float
    var minPx: Float
    var fishHalf: Float
    var fade: Float
    var glide: Float
}

/// Matches `RingInstance` in Shaders.metal (32 bytes).
struct RingInstance {
    var pos: SIMD2<Float>
    var radius: Float
    var age: Float
    var hue: Float
    var kind: Float
    var pad: SIMD2<Float> = .zero
}

/// Where the camera looks. Gestures change it on the main thread; the renderer reads it there too.
final class Camera {
    var center = SIMD2<Float>(450, 300)
    var zoom: Float = 1
    var follow = false
    var viewPoints = CGSize(width: 390, height: 844)
    var worldSize = SIMD2<Float>(900, 600)
    var placed = false

    private var fill: Float {
        max(Float(viewPoints.width) / worldSize.x, Float(viewPoints.height) / worldSize.y)
    }
    private var fit: Float {
        min(Float(viewPoints.width) / worldSize.x, Float(viewPoints.height) / worldSize.y)
    }
    var minZoom: Float { max(0.05, fit / fill) }
    var pointsPerUnit: Float { fill * zoom }

    func toWorld(_ pt: CGPoint) -> SIMD2<Float> {
        let rel = SIMD2(Float(pt.x - viewPoints.width / 2), Float(pt.y - viewPoints.height / 2)) / pointsPerUnit
        let w = center + rel
        return SIMD2(wrapInto(w.x, worldSize.x), wrapInto(w.y, worldSize.y))
    }

    func pan(byPoints delta: CGSize) {
        follow = false
        center -= SIMD2(Float(delta.width), Float(delta.height)) / pointsPerUnit
        center = SIMD2(wrapInto(center.x, worldSize.x), wrapInto(center.y, worldSize.y))
    }

    func scaleZoom(_ factor: Float) {
        zoom = min(40, max(minZoom, zoom * factor))
    }

    /// Pinch zoom that keeps the point under the fingers still.
    func scaleZoom(_ factor: Float, around pt: CGPoint) {
        let rel = SIMD2(Float(pt.x - viewPoints.width / 2), Float(pt.y - viewPoints.height / 2))
        let before = rel / pointsPerUnit
        scaleZoom(factor)
        guard !follow else { return }
        let after = rel / pointsPerUnit
        center += before - after
        center = SIMD2(wrapInto(center.x, worldSize.x), wrapInto(center.y, worldSize.y))
    }

    func reset() {
        zoom = 1
        center = worldSize / 2
        follow = false
    }
}

final class Renderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let sim: Simulation
    private let camera: Camera

    private let background: MTLRenderPipelineState
    private let composite: MTLRenderPipelineState
    private let lightsPipe: MTLRenderPipelineState
    private let fishPipe: MTLRenderPipelineState
    private let ringPipe: MTLRenderPipelineState
    private let fadePipe: MTLRenderPipelineState
    private let trailPipe: MTLRenderPipelineState

    private var trail: MTLTexture?
    private var trailNeedsClear = true
    private var trailStamp = -1

    private let inflight = DispatchSemaphore(value: 3)
    private var slot = 0
    private var fishBuffers = [MTLBuffer?](repeating: nil, count: 3)
    private var lightBuffers = [MTLBuffer?](repeating: nil, count: 3)
    private var ringBuffers = [MTLBuffer?](repeating: nil, count: 3)

    private struct Spark { var pos: SIMD2<Float>; var hue: Float; var born: Float; var kind: Float }
    private var sparks: [Spark] = []
    private var snapshot: RenderSnapshot?
    private var snapshotStamp = 0
    private var snapshotArrival: Double = 0
    private var snapshotInterval: Double = 1.0 / 30
    private let startTime = CACurrentMediaTime()

    private static let trailFormat: MTLPixelFormat = .rgba16Float

    init?(view: MTKView, sim: Simulation, camera: Camera) {
        guard let device = view.device ?? MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        self.device = device
        self.queue = queue
        self.sim = sim
        self.camera = camera

        func pipeline(_ vertex: String, _ fragment: String, format: MTLPixelFormat, blended: Bool) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: vertex)
            d.fragmentFunction = library.makeFunction(name: fragment)
            d.colorAttachments[0].pixelFormat = format
            if blended {
                // Premultiplied alpha. A fragment with alpha 0 simply adds light.
                let a = d.colorAttachments[0]!
                a.isBlendingEnabled = true
                a.rgbBlendOperation = .add
                a.alphaBlendOperation = .add
                a.sourceRGBBlendFactor = .one
                a.sourceAlphaBlendFactor = .one
                a.destinationRGBBlendFactor = .oneMinusSourceAlpha
                a.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            return try? device.makeRenderPipelineState(descriptor: d)
        }

        let screen = view.colorPixelFormat
        guard let bg = pipeline("fullscreenVertex", "backgroundFragment", format: screen, blended: false),
              let comp = pipeline("fullscreenVertex", "compositeFragment", format: screen, blended: true),
              let lights = pipeline("lightVertex", "lightFragment", format: screen, blended: true),
              let fish = pipeline("fishVertex", "fishFragment", format: screen, blended: true),
              let ring = pipeline("ringVertex", "ringFragment", format: screen, blended: true),
              let fade = pipeline("fullscreenVertex", "fadeFragment", format: Renderer.trailFormat, blended: true),
              let trailDots = pipeline("fishVertex", "trailFragment", format: Renderer.trailFormat, blended: true)
        else { trace("renderer: a pipeline failed to build"); return nil }
        background = bg; composite = comp; lightsPipe = lights; fishPipe = fish
        ringPipe = ring; fadePipe = fade; trailPipe = trailDots
        super.init()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        trail = nil
    }

    private func ensureTrail(_ size: CGSize) -> MTLTexture? {
        let w = max(1, Int(size.width)), h = max(1, Int(size.height))
        if let t = trail, t.width == w, t.height == h { return t }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Renderer.trailFormat, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        trail = device.makeTexture(descriptor: d)
        trailNeedsClear = true
        return trail
    }

    private func upload<T>(_ items: [T], into buffers: inout [MTLBuffer?]) -> MTLBuffer? {
        guard !items.isEmpty else { return nil }
        let bytes = MemoryLayout<T>.stride * items.count
        if buffers[slot] == nil || buffers[slot]!.length < bytes {
            buffers[slot] = device.makeBuffer(length: bytes + bytes / 2, options: .storageModeShared)
        }
        guard let buffer = buffers[slot] else { return nil }
        items.withUnsafeBytes { raw in
            if let base = raw.baseAddress { buffer.contents().copyMemory(from: base, byteCount: bytes) }
        }
        return buffer
    }

    /// GPU-engine snapshots already live in a Metal buffer; CPU snapshots are copied in.
    private func buffer<T>(for source: InstanceSource<T>, into buffers: inout [MTLBuffer?]) -> MTLBuffer? {
        switch source {
        case .array(let items): return upload(items, into: &buffers)
        case .buffer(let b, let count): return count > 0 ? b : nil
        }
    }

    private var framesDrawn = 0

    func draw(in view: MTKView) {
        framesDrawn += 1
        if framesDrawn == 1 || framesDrawn == 600 { trace("frame \(framesDrawn), drawable \(Int(view.drawableSize.width))×\(Int(view.drawableSize.height))") }
        let (fresh, events) = sim.takeSnapshot()
        let clock = CACurrentMediaTime()
        if let fresh {
            snapshot = fresh
            snapshotStamp &+= 1
            snapshotInterval = min(0.1, max(1.0 / 240, clock - snapshotArrival))
            snapshotArrival = clock
        }
        guard let snap = snapshot else { return }
        let now = Float(CACurrentMediaTime() - startTime)

        for e in events {
            sparks.append(Spark(pos: e.pos, hue: e.hue, born: now, kind: e.kind == .drop ? 1 : 0))
        }
        sparks.removeAll { now - $0.born > ($0.kind == 1 ? 1.4 : 0.6) }
        if sparks.count > 400 { sparks.removeFirst(sparks.count - 400) }

        // Camera
        camera.viewPoints = view.bounds.size
        if camera.worldSize != snap.worldSize || !camera.placed {
            camera.worldSize = snap.worldSize
            camera.reset()
            camera.placed = true
            trailNeedsClear = true
        }
        camera.zoom = max(camera.minZoom, camera.zoom)
        if camera.follow, let target = snap.selectedPos {
            let dx = wrapDelta(target.x - camera.center.x, snap.worldSize.x)
            let dy = wrapDelta(target.y - camera.center.y, snap.worldSize.y)
            camera.center += SIMD2(dx, dy) * 0.18
            camera.center = SIMD2(wrapInto(camera.center.x, snap.worldSize.x), wrapInto(camera.center.y, snap.worldSize.y))
        }

        let contentScale = Float(view.contentScaleFactor)
        let size = view.drawableSize
        var u = Uniforms(viewSize: SIMD2(Float(size.width), Float(size.height)),
                         camCenter: camera.center,
                         worldSize: snap.worldSize,
                         scale: camera.pointsPerUnit * contentScale,
                         time: now,
                         minPx: 1.6 * contentScale,
                         fishHalf: 9,
                         fade: 0.11,
                         glide: Float(min(1, max(0, (clock - snapshotArrival) / snapshotInterval))))

        guard let drawable = view.currentDrawable,
              let pass = view.currentRenderPassDescriptor,
              let trailTex = ensureTrail(size) else { return }

        inflight.wait()
        slot = (slot + 1) % 3

        let fishBuffer = buffer(for: snap.fish, into: &fishBuffers)
        let lightBuffer = buffer(for: snap.lights, into: &lightBuffers)

        var rings: [RingInstance] = []
        if let p = snap.selectedPos {
            rings.append(RingInstance(pos: p, radius: snap.selectedVision, age: 0, hue: snap.selectedHue, kind: 2))
        }
        let worldScale = (snap.worldSize.x / World.baseWidth)
        for s in sparks {
            let life: Float = s.kind == 1 ? 1.4 : 0.6
            let radius: Float = s.kind == 1 ? 70 * max(1, worldScale * 0.5) : 16
            rings.append(RingInstance(pos: s.pos, radius: radius, age: min(1, (now - s.born) / life), hue: s.hue, kind: s.kind))
        }
        if let p = snap.selectedPos {
            rings.append(RingInstance(pos: p, radius: 20, age: 0, hue: snap.selectedHue, kind: 3))
        }
        let ringBuffer = upload(rings, into: &ringBuffers)

        guard let cmd = queue.makeCommandBuffer() else { inflight.signal(); return }
        let semaphore = inflight
        cmd.addCompletedHandler { _ in semaphore.signal() }

        // 1. Trails: fade the old frame, add this sim frame's swimmers (only when the sim moved).
        if snapshotStamp != trailStamp || trailNeedsClear {
            trailStamp = snapshotStamp
            let tp = MTLRenderPassDescriptor()
            tp.colorAttachments[0].texture = trailTex
            tp.colorAttachments[0].loadAction = trailNeedsClear ? .clear : .load
            tp.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            tp.colorAttachments[0].storeAction = .store
            trailNeedsClear = false
            if let enc = cmd.makeRenderCommandEncoder(descriptor: tp) {
                enc.setRenderPipelineState(fadePipe)
                enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 1)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                if let fishBuffer, snap.fish.count <= 300_000 {
                    var tu = u
                    tu.glide = 1
                    tu.fishHalf = 2.4
                    tu.minPx = 1.2 * contentScale
                    enc.setRenderPipelineState(trailPipe)
                    enc.setVertexBuffer(fishBuffer, offset: 0, index: 0)
                    enc.setVertexBytes(&tu, length: MemoryLayout<Uniforms>.stride, index: 1)
                    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: snap.fish.count)
                }
                enc.endEncoding()
            }
        }

        // 2. The frame
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0.02, green: 0.05, blue: 0.08, alpha: 1)
        if let enc = cmd.makeRenderCommandEncoder(descriptor: pass) {
            enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 1)
            enc.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 1)

            enc.setRenderPipelineState(background)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

            enc.setRenderPipelineState(composite)
            enc.setFragmentTexture(trailTex, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

            if let lightBuffer {
                enc.setRenderPipelineState(lightsPipe)
                enc.setVertexBuffer(lightBuffer, offset: 0, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: snap.lights.count)
            }
            if let fishBuffer {
                enc.setRenderPipelineState(fishPipe)
                enc.setVertexBuffer(fishBuffer, offset: 0, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: snap.fish.count)
            }
            if let ringBuffer {
                enc.setRenderPipelineState(ringPipe)
                enc.setVertexBuffer(ringBuffer, offset: 0, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: rings.count)
            }
            enc.endEncoding()
        }

        cmd.present(drawable)
        cmd.commit()
    }
}
