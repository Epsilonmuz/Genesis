import Foundation
import Metal
import QuartzCore

/// Matches `SimParams` in Sim.metal (20 × 4 = 80 bytes).
struct SimParams {
    var n: UInt32
    var lightCount: UInt32
    var cellsX: UInt32
    var cellsY: UInt32
    var width: Float
    var height: Float
    var cellW: Float
    var cellH: Float
    var seedLo: UInt32
    var seedHi: UInt32
    var g: UInt32
    var t: UInt32
    var habitat: UInt32
    var scale: Float
    var mutation: Float
    var crossover: UInt32
    var watch: UInt32
    var genBaseUid: UInt32
    var focus: Int32
    var resetPrev: UInt32
}

/// The Genesis world on the GPU, for 65,536 up to 1,048,576 swimmers.
/// Each tick is seven compute passes (grid clear/count/scan/scatter, think, resolve, respawn),
/// many ticks go into one command buffer, and the renderer draws straight from the GPU buffers.
/// Buffers use shared memory, so the CPU reads them directly for stats, the inspector and saves.
final class GPUWorld: SimEngine {
    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private var pipes: [String: MTLComputePipelineState] = [:]

    private(set) var config: WorldConfig
    let n: Int
    let scale: Float
    let width: Float
    let height: Float
    private(set) var g = 1
    private(set) var t = 0
    private(set) var genBaseUid: UInt32 = 1
    private var nextUid: UInt32
    private(set) var history: [GenStats] = []
    private(set) var notes: [String] = []
    private var intervened = false
    private var rng: SplitMix64
    var watchIndex = -1

    private let cellsX: Int
    private let cellsY: Int
    private let cellW: Float
    private let cellH: Float
    private(set) var lightCount = 0

    // Swimmers
    private let state: MTLBuffer            // float4: x, y, heading, previous turn
    private var genome: [MTLBuffer]         // ping-pong across generations
    private var fam: [MTLBuffer]
    private var cur = 0
    private let haul: MTLBuffer
    private let parent: MTLBuffer
    private let cand: MTLBuffer
    private let prevPos: MTLBuffer
    private var fishOut: [MTLBuffer]
    private var fishSlot = 0
    private var packedGeneration = -1

    // Lights and their grid
    private var lights: MTLBuffer
    private var claim: MTLBuffer
    private var items: MTLBuffer
    private let counts: MTLBuffer
    private let starts: MTLBuffer
    private let cursor: MTLBuffer

    // Small read-backs
    private let watchBuf: MTLBuffer
    private let eventCount: MTLBuffer
    private let eventBuf: MTLBuffer
    private var events: [SimEvent] = []

    private var secondsPerTick: Double = 0.0005
    private let isA19: Bool

    var checksPerTick: Int { n * 9 * lightCount / max(1, cellsX * cellsY) }
    var engineName: String { isA19 ? "GPU · Apple10 (A19)" : "GPU · Metal" }

    // MARK: Creation

    init?(config: WorldConfig) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        self.device = device
        self.queue = queue
        self.config = config
        n = config.population
        scale = (Float(n) / 160).squareRoot()
        width = World.baseWidth * scale
        height = World.baseHeight * scale
        rng = SplitMix64(seed: config.seed)
        nextUid = 1 + UInt32(n)
        cellsX = max(1, Int(width / 240)); cellsY = max(1, Int(height / 240))
        cellW = width / Float(cellsX); cellH = height / Float(cellsY)
        if #available(iOS 26.0, *) { isA19 = device.supportsFamily(.apple10) } else { isA19 = false }

        for name in ["gridClear", "gridCount", "gridScan", "gridScatter", "think", "resolve",
                     "respawn", "scatterLights", "evolve", "clearHaul", "packFish"] {
            guard let fn = library.makeFunction(name: name),
                  let p = try? device.makeComputePipelineState(function: fn) else { return nil }
            pipes[name] = p
        }

        func buf(_ bytes: Int) -> MTLBuffer? { device.makeBuffer(length: max(16, bytes), options: .storageModeShared) }
        let fishStride = MemoryLayout<FishInstance>.stride
        guard let st = buf(n * 16),
              let g0 = buf(n * Brain.genes * 4), let g1 = buf(n * Brain.genes * 4),
              let f0 = buf(n * 4), let f1 = buf(n * 4),
              let h = buf(n * 4), let par = buf(n * 4), let cd = buf(n * 4), let pp = buf(n * 8),
              let o0 = buf(n * fishStride), let o1 = buf(n * fishStride), let o2 = buf(n * fishStride),
              let cn = buf(cellsX * cellsY * 4), let ss = buf((cellsX * cellsY + 1) * 4), let cu = buf(cellsX * cellsY * 4),
              let w = buf(16), let ec = buf(16), let ev = buf(256 * 16),
              let l = buf(16), let c = buf(16), let it = buf(16)
        else { return nil }
        state = st; genome = [g0, g1]; fam = [f0, f1]; haul = h; parent = par; cand = cd; prevPos = pp
        fishOut = [o0, o1, o2]; counts = cn; starts = ss; cursor = cu
        watchBuf = w; eventCount = ec; eventBuf = ev
        lights = l; claim = c; items = it

        // Founders (CPU, seeded)
        let G = genome[0].contents().bindMemory(to: Float.self, capacity: n * Brain.genes)
        let S = state.contents().bindMemory(to: SIMD4<Float>.self, capacity: n)
        let F = fam[0].contents().bindMemory(to: Int32.self, capacity: n)
        for i in 0..<n {
            for j in 0..<Brain.genes { G[i * Brain.genes + j] = j < 2 ? rng.unit() : rng.unit() * 3 - 1.5 }
            F[i] = Int32(i)
            S[i] = SIMD4(rng.unit() * width, rng.unit() * height, rng.unit() * 6, 0)
        }
        memset(haul.contents(), 0, n * 4)
        memset(parent.contents(), 0, n * 4)
        guard allocateLights(config.density * n / 160) else { return nil }
        scatterAllLights()
        note("A new world with \(n.formatted()) founding families, on the GPU")
    }

    convenience init?(save s: WorldSave) throws {
        try s.validate()
        self.init(config: s.config)
        g = s.g; t = s.t
        genBaseUid = s.genBaseUid; nextUid = s.nextUid
        let G = genome[cur].contents().bindMemory(to: Float.self, capacity: n * Brain.genes)
        for i in 0..<(n * Brain.genes) { G[i] = s.genome[i] }
        let S = state.contents().bindMemory(to: SIMD4<Float>.self, capacity: n)
        let F = fam[cur].contents().bindMemory(to: Int32.self, capacity: n)
        let K = haul.contents().bindMemory(to: UInt32.self, capacity: n)
        let P = parent.contents().bindMemory(to: UInt32.self, capacity: n)
        for i in 0..<n {
            S[i] = SIMD4(wrapInto(s.x[i], width), wrapInto(s.y[i], height), s.d[i], s.u[i])
            F[i] = s.fam[i]; K[i] = UInt32(max(0, s.k[i])); P[i] = s.parent[i]
        }
        guard allocateLights(s.lx.count) else { return nil }
        let L = lights.contents().bindMemory(to: LightInstance.self, capacity: lightCount)
        for j in 0..<lightCount {
            L[j] = LightInstance(pos: SIMD2(wrapInto(s.lx[j], width), wrapInto(s.ly[j], height)), phase: Float(j % 31) * 0.71)
        }
        history = s.history
        notes = s.notes
        intervened = s.intervened
    }

    private func allocateLights(_ count: Int) -> Bool {
        let c = max(15, count)
        guard let l = device.makeBuffer(length: c * MemoryLayout<LightInstance>.stride, options: .storageModeShared),
              let cl = device.makeBuffer(length: c * 4, options: .storageModeShared),
              let it = device.makeBuffer(length: c * 4, options: .storageModeShared) else { return false }
        memset(cl.contents(), 0xFF, c * 4)
        lights = l; claim = cl; items = it
        lightCount = c
        return true
    }

    // MARK: GPU plumbing

    private func params(t: Int, g: Int? = nil) -> SimParams {
        let habitat: UInt32
        switch config.habitat {
        case .scattered: habitat = 0
        case .twoIslands: habitat = 1
        case .movingOasis: habitat = 2
        }
        return SimParams(n: UInt32(n), lightCount: UInt32(lightCount), cellsX: UInt32(cellsX), cellsY: UInt32(cellsY),
                         width: width, height: height, cellW: cellW, cellH: cellH,
                         seedLo: UInt32(truncatingIfNeeded: config.seed), seedHi: UInt32(truncatingIfNeeded: config.seed >> 32),
                         g: UInt32(g ?? self.g), t: UInt32(t), habitat: habitat, scale: scale, mutation: config.mutation,
                         crossover: config.selection == .crossover ? 1 : 0,
                         watch: watchIndex >= 0 && watchIndex < n ? UInt32(watchIndex) : 0xFFFF_FFFF,
                         genBaseUid: genBaseUid, focus: -1, resetPrev: 0)
    }

    private func dispatch(_ enc: MTLComputeCommandEncoder, _ name: String, _ count: Int,
                          _ buffers: [Int: MTLBuffer], _ prm: inout SimParams) {
        guard count > 0, let p = pipes[name] else { return }
        enc.setComputePipelineState(p)
        for (index, b) in buffers { enc.setBuffer(b, offset: 0, index: index) }
        enc.setBytes(&prm, length: MemoryLayout<SimParams>.stride, index: 1)
        let w = min(p.maxTotalThreadsPerThreadgroup, 256)
        enc.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                            threadsPerThreadgroup: MTLSize(width: w, height: 1, depth: 1))
    }

    private func encodeTick(_ enc: MTLComputeCommandEncoder, t tick: Int) {
        var prm = params(t: tick)
        let cells = cellsX * cellsY
        dispatch(enc, "gridClear", cells, [0: counts], &prm)
        dispatch(enc, "gridCount", lightCount, [0: lights, 2: counts], &prm)
        if let scan = pipes["gridScan"] {
            enc.setComputePipelineState(scan)
            enc.setBuffer(counts, offset: 0, index: 2)
            enc.setBuffer(starts, offset: 0, index: 3)
            enc.setBuffer(cursor, offset: 0, index: 4)
            enc.setBytes(&prm, length: MemoryLayout<SimParams>.stride, index: 1)
            let w = min(1024, scan.maxTotalThreadsPerThreadgroup)
            enc.dispatchThreadgroups(MTLSize(width: 1, height: 1, depth: 1),
                                     threadsPerThreadgroup: MTLSize(width: w, height: 1, depth: 1))
        }
        dispatch(enc, "gridScatter", lightCount, [0: lights, 4: cursor, 5: items], &prm)
        dispatch(enc, "think", n, [0: state, 2: genome[cur], 3: lights, 4: starts, 5: items,
                                   6: cand, 7: claim, 8: watchBuf], &prm)
        dispatch(enc, "resolve", n, [0: cand, 2: claim, 3: haul, 4: lights, 5: fam[cur],
                                     6: eventCount, 7: eventBuf], &prm)
        dispatch(enc, "respawn", lightCount, [0: lights, 2: claim], &prm)
    }

    private func run(_ encode: (MTLComputeCommandEncoder) -> Void) -> Double {
        guard let cmd = queue.makeCommandBuffer(), let enc = cmd.makeComputeCommandEncoder() else { return 0 }
        encode(enc)
        enc.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        return max(0, cmd.gpuEndTime - cmd.gpuStartTime)
    }

    private func scatterAllLights() {
        var prm = params(t: 0)
        _ = run { enc in self.dispatch(enc, "scatterLights", self.lightCount, [0: self.lights, 2: self.claim], &prm) }
    }

    // MARK: Engine protocol

    func advance(maxTicks: Int, deadline: Double) -> Int {
        let room = Int(max(1, (deadline - CACurrentMediaTime()) / max(1e-6, secondsPerTick)))
        let count = min(maxTicks, World.ticksPerGeneration - t, room, 1200)
        guard count > 0 else { return 0 }
        memset(eventCount.contents(), 0, 4)
        let start = t
        let gpu = run { enc in
            for k in 0..<count { self.encodeTick(enc, t: start + k) }
        }
        if gpu > 0 { secondsPerTick = secondsPerTick * 0.7 + (gpu / Double(count)) * 0.3 }
        t += count

        let found = min(256, Int(eventCount.contents().load(as: UInt32.self)))
        let E = eventBuf.contents().bindMemory(to: SIMD4<Float>.self, capacity: 256)
        for e in 0..<found where events.count < 512 {
            events.append(SimEvent(kind: .catchSpark, pos: SIMD2(E[e].x, E[e].y), hue: E[e].z))
        }
        if t >= World.ticksPerGeneration { endGeneration() }
        return count
    }

    private func endGeneration() {
        let stats = currentStats()
        history.append(stats)
        if history.count > 5000 { history.removeFirst(history.count - 5000) }

        let next = 1 - cur
        var prm = params(t: World.ticksPerGeneration)
        var scatter = params(t: 0, g: g + 1)
        _ = run { enc in
            self.dispatch(enc, "evolve", self.n, [0: self.genome[self.cur], 2: self.genome[next], 3: self.haul,
                                                  4: self.fam[self.cur], 5: self.fam[next], 6: self.parent, 7: self.state], &prm)
            self.dispatch(enc, "clearHaul", self.n, [0: self.haul], &prm)
            self.dispatch(enc, "scatterLights", self.lightCount, [0: self.lights, 2: self.claim], &scatter)
        }
        cur = next
        g += 1
        t = 0
        genBaseUid = nextUid
        nextUid &+= UInt32(n)
        intervened = false
        let after = familyCount()
        if after < stats.families { note("\(after.formatted()) founding families remain") }
    }

    private func currentStats() -> GenStats {
        let G = genome[cur].contents().bindMemory(to: Float.self, capacity: n * Brain.genes)
        let K = haul.contents().bindMemory(to: UInt32.self, capacity: n)
        var catches = 0, best = 0
        var speed: Double = 0, vision: Double = 0
        for i in 0..<n {
            let c = Int(K[i])
            catches += c
            best = max(best, c)
            speed += Double(0.65 + 2.1 * G[i * Brain.genes])
            vision += Double(35 + 200 * G[i * Brain.genes + 1])
        }
        let dn = Double(n)
        return GenStats(g: g, meanCatch: Double(catches) / dn, bestCatch: best, families: familyCount(),
                        meanSpeed: speed / dn, meanVision: vision / dn, intervened: intervened)
    }

    func takeEvents() -> [SimEvent] {
        let e = events
        events.removeAll(keepingCapacity: true)
        return e
    }

    func renderPayload(focusFamily: Int32?) -> (fish: InstanceSource<FishInstance>, lights: InstanceSource<LightInstance>) {
        fishSlot = (fishSlot + 1) % fishOut.count
        let out = fishOut[fishSlot]
        var prm = params(t: t)
        prm.focus = focusFamily ?? -1
        prm.resetPrev = packedGeneration == g ? 0 : 1
        packedGeneration = g
        _ = run { enc in
            self.dispatch(enc, "packFish", self.n, [0: self.state, 2: self.genome[self.cur], 3: self.fam[self.cur],
                                                    4: self.prevPos, 5: out], &prm)
        }
        return (.buffer(out, n), .buffer(lights, lightCount))
    }

    func swimmer(_ i: Int) -> SwimmerInfo {
        let G = genome[cur].contents().bindMemory(to: Float.self, capacity: n * Brain.genes)
        let S = state.contents().bindMemory(to: SIMD4<Float>.self, capacity: n)
        let W = watchBuf.contents().bindMemory(to: SIMD4<Float>.self, capacity: 1)
        let s = S[i], w = W[0]
        return SwimmerInfo(pos: SIMD2(s.x, s.y),
                           genome: Array(UnsafeBufferPointer(start: G + i * Brain.genes, count: Brain.genes)),
                           catches: Int(haul.contents().load(fromByteOffset: i * 4, as: UInt32.self)),
                           family: fam[cur].contents().load(fromByteOffset: i * 4, as: Int32.self),
                           parent: parent.contents().load(fromByteOffset: i * 4, as: UInt32.self),
                           inputs: i == watchIndex ? [w.x, w.y, w.z, w.w] : [0, 0, 0, 0])
    }

    func children(of uid: UInt32) -> [Int] {
        let P = parent.contents().bindMemory(to: UInt32.self, capacity: n)
        var out: [Int] = []
        for i in 0..<n where P[i] == uid { out.append(i) }
        return out
    }

    func familyCount() -> Int {
        let F = fam[cur].contents().bindMemory(to: Int32.self, capacity: n)
        var seen = [Bool](repeating: false, count: n)
        var count = 0
        for i in 0..<n {
            let f = Int(F[i])
            if f >= 0 && f < n && !seen[f] { seen[f] = true; count += 1 }
        }
        return count
    }

    func topFamilies(_ limit: Int) -> [(family: Int32, count: Int)] {
        let F = fam[cur].contents().bindMemory(to: Int32.self, capacity: n)
        var counts = [Int32](repeating: 0, count: n)
        for i in 0..<n {
            let f = Int(F[i])
            if f >= 0 && f < n { counts[f] += 1 }
        }
        var top: [(Int32, Int)] = []
        for (f, c) in counts.enumerated() where c > 0 {
            if top.count < limit || Int(c) > top[top.count - 1].1 {
                top.append((Int32(f), Int(c)))
                top.sort { $0.1 > $1.1 }
                if top.count > limit { top.removeLast() }
            }
        }
        return top.map { (family: $0.0, count: $0.1) }
    }

    func nearestSwimmer(to p: SIMD2<Float>, within radius: Float) -> Int? {
        let S = state.contents().bindMemory(to: SIMD4<Float>.self, capacity: n)
        var best = radius * radius
        var found: Int?
        for i in 0..<n {
            let dx = wrapDelta(S[i].x - p.x, width), dy = wrapDelta(S[i].y - p.y, height)
            let dd = dx * dx + dy * dy
            if dd < best { best = dd; found = i }
        }
        return found
    }

    func dropLights(at p: SIMD2<Float>) {
        let count = min(lightCount, 15 * max(1, n / 160))
        let spread = 60 * max(1, scale * 0.5)
        let L = lights.contents().bindMemory(to: LightInstance.self, capacity: lightCount)
        for j in 0..<count {
            L[j].pos = SIMD2(wrapInto(p.x + rng.unit() * spread - spread / 2, width),
                             wrapInto(p.y + rng.unit() * spread - spread / 2, height))
        }
        intervened = true
        events.append(SimEvent(kind: .drop, pos: p, hue: 0.12))
        note("dropped \(count.formatted()) lights at \(Int(p.x)), \(Int(p.y))")
    }

    func apply(habitat: Habitat, density: Int, mutation: Float) {
        let newDensity = max(15, min(160, density))
        let densityChanged = newDensity != config.density
        let rescatter = densityChanged || habitat != config.habitat
        guard rescatter || mutation != config.mutation else { return }
        config.habitat = habitat
        config.density = newDensity
        config.mutation = max(0, min(50, mutation))
        if densityChanged { _ = allocateLights(config.density * n / 160) }
        if rescatter { scatterAllLights() }
        intervened = true
        note("\(habitat.rawValue), \(config.density) lights, \(Int(config.mutation))% mutation")
    }

    func apply(selection: Selection) {
        guard selection != config.selection else { return }
        config.selection = selection
        intervened = true
        note("Selection: \(selection.rawValue)")
    }

    private func note(_ text: String) {
        notes.insert("G\(g) · \(text)", at: 0)
        if notes.count > 30 { notes.removeLast(notes.count - 30) }
    }

    // MARK: Saving

    func save() -> WorldSave {
        let G = genome[cur].contents().bindMemory(to: Float.self, capacity: n * Brain.genes)
        let S = state.contents().bindMemory(to: SIMD4<Float>.self, capacity: n)
        let K = haul.contents().bindMemory(to: UInt32.self, capacity: n)
        let F = fam[cur].contents().bindMemory(to: Int32.self, capacity: n)
        let P = parent.contents().bindMemory(to: UInt32.self, capacity: n)
        let L = lights.contents().bindMemory(to: LightInstance.self, capacity: lightCount)
        var x = [Float](repeating: 0, count: n), y = x, d = x, u = x
        var k = [Int32](repeating: 0, count: n)
        for i in 0..<n {
            let s = S[i]
            x[i] = s.x; y[i] = s.y; d[i] = s.z; u[i] = s.w
            k[i] = Int32(clamping: K[i])
        }
        return WorldSave(version: WorldSave.currentVersion, config: config, g: g, t: t, rng: rng,
                         nextUid: nextUid, genBaseUid: genBaseUid,
                         genome: Array(UnsafeBufferPointer(start: G, count: n * Brain.genes)),
                         x: x, y: y, d: d, u: u, k: k,
                         fam: Array(UnsafeBufferPointer(start: F, count: n)),
                         parent: Array(UnsafeBufferPointer(start: P, count: n)),
                         lx: (0..<lightCount).map { L[$0].pos.x },
                         ly: (0..<lightCount).map { L[$0].pos.y },
                         history: history, notes: notes, intervened: intervened)
    }
}
