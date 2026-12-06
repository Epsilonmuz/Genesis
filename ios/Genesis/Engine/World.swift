import Foundation
import QuartzCore

/// The Genesis world. Same equations as the web engine (see the repo's CLAUDE.md), rebuilt for
/// iPhone silicon:
///  • a uniform spatial grid, so each swimmer only checks lights in the 3×3 cells around it
///    instead of every light in the tank;
///  • the sense → think → swim phase runs across every CPU core at once;
///  • collection is then resolved in swimmer order on one core, so results stay deterministic;
///  • one seeded random stream, saved with the world.
/// Only the simulation thread touches a World.
final class World: SimEngine {
    static let ticksPerGeneration = 600
    static let baseWidth: Float = 900
    static let baseHeight: Float = 600

    private(set) var config: WorldConfig
    let n: Int
    let scale: Float
    let width: Float
    let height: Float

    private(set) var g = 1
    private(set) var t = 0
    private(set) var rng: SplitMix64
    private(set) var nextUid: UInt32
    private(set) var genBaseUid: UInt32

    // Swimmers (structure of arrays)
    private(set) var genome: Buf<Float>
    private(set) var x: Buf<Float>
    private(set) var y: Buf<Float>
    private(set) var d: Buf<Float>
    private(set) var u: Buf<Float>
    private(set) var k: Buf<Int32>
    private(set) var fam: Buf<Int32>
    private(set) var parent: Buf<UInt32>
    private let cand: Buf<Int32>

    // Lights
    private(set) var lightCount = 0
    private(set) var lx = Buf<Float>(1, 0)
    private(set) var ly = Buf<Float>(1, 0)
    private var taken = Buf<UInt8>(1, 0)

    // Spatial grid over the lights
    private let cellsX: Int
    private let cellsY: Int
    private let cellW: Float
    private let cellH: Float
    private let cellStart: Buf<Int32>
    private let cellCursor: Buf<Int32>
    private var cellItems = Buf<Int32>(1, 0)

    // Parallelism
    let chunkCount: Int
    private let checks: Buf<Int>
    private(set) var lastChecks = 0

    // Inspector support: the sim thread writes the watched swimmer's inputs here
    var watchIndex = -1
    let watchInputs = Buf<Float>(4, 0)

    // Record
    private(set) var history: [GenStats] = []
    private(set) var notes: [String] = []
    private(set) var intervened = false
    var events: [SimEvent] = []
    private var eaten: [Int] = []

    var checksPerTick: Int { lastChecks }
    var engineName: String { "CPU · \(ProcessInfo.processInfo.activeProcessorCount) cores" }
    private var lastFish: [FishInstance]?
    private var lastFishGeneration = 0

    // MARK: Creation

    init(config: WorldConfig) {
        self.config = config
        n = max(16, config.population)
        scale = (Float(n) / 160).squareRoot()
        width = World.baseWidth * scale
        height = World.baseHeight * scale
        rng = SplitMix64(seed: config.seed)

        genome = Buf(n * Brain.genes, 0)
        x = Buf(n, 0); y = Buf(n, 0); d = Buf(n, 0); u = Buf(n, 0)
        k = Buf(n, 0); fam = Buf(n, 0); parent = Buf(n, 0); cand = Buf(n, -1)

        cellsX = max(1, Int(width / 240)); cellsY = max(1, Int(height / 240))
        cellW = width / Float(cellsX); cellH = height / Float(cellsY)
        cellStart = Buf(cellsX * cellsY + 1, 0)
        cellCursor = Buf(cellsX * cellsY, 0)

        let cores = ProcessInfo.processInfo.activeProcessorCount
        chunkCount = n >= 512 ? max(1, min(n / 128, cores * 4)) : 1
        checks = Buf(chunkCount, 0)

        genBaseUid = 1
        nextUid = 1 + UInt32(n)

        for i in 0..<n {
            let a = genome.p + i * Brain.genes
            for j in 0..<Brain.genes { a[j] = j < 2 ? rng.unit() : rng.unit() * 3 - 1.5 }
            fam[i] = Int32(i)
            x[i] = rng.unit() * width
            y[i] = rng.unit() * height
            d[i] = rng.unit() * 6
        }
        rescatter()
        note("A new world with \(n.formatted()) founding families")
    }

    // MARK: Lights

    private func spawnLight() -> (Float, Float) {
        var px = rng.unit() * width
        var py = rng.unit() * height
        if config.habitat != .scattered {
            let s = scale
            let time = Float(g * World.ticksPerGeneration + t) / 450
            if config.habitat == .twoIslands {
                px = (rng.unit() < 0.5 ? 0.25 : 0.75) * width + 160 * s * (rng.unit() + rng.unit() - 1)
                py = 0.5 * height + 130 * s * (rng.unit() + rng.unit() - 1)
            } else {
                px = 0.5 * width + 290 * s * cosf(time) + 160 * s * (rng.unit() + rng.unit() - 1)
                py = 0.5 * height + 150 * s * sinf(time) + 130 * s * (rng.unit() + rng.unit() - 1)
            }
            px = wrapInto(px, width)
            py = wrapInto(py, height)
        }
        return (px, py)
    }

    private func allocateLights(_ count: Int) {
        lightCount = max(15, count)
        lx = Buf(lightCount, 0); ly = Buf(lightCount, 0)
        taken = Buf(lightCount, 0)
        cellItems = Buf(lightCount, 0)
    }

    private func rescatter() {
        allocateLights(config.density * n / 160)
        for j in 0..<lightCount {
            let (px, py) = spawnLight()
            lx[j] = px; ly[j] = py
        }
        rebuildGrid()
    }

    @inline(__always) private func cellOf(_ px: Float, _ py: Float) -> Int {
        let cx = min(cellsX - 1, max(0, Int(px / cellW)))
        let cy = min(cellsY - 1, max(0, Int(py / cellH)))
        return cy * cellsX + cx
    }

    private func rebuildGrid() {
        let cells = cellsX * cellsY
        let cs = cellStart.p
        for c in 0...cells { cs[c] = 0 }
        for j in 0..<lightCount { cs[cellOf(lx[j], ly[j]) + 1] += 1 }
        for c in 0..<cells { cs[c + 1] += cs[c] }
        for c in 0..<cells { cellCursor[c] = cs[c] }
        for j in 0..<lightCount {
            let c = cellOf(lx[j], ly[j])
            cellItems[Int(cellCursor[c])] = Int32(j)
            cellCursor[c] += 1
        }
    }

    // MARK: One tick

    func tick() {
        let n = self.n, W = width, H = height
        let G = genome.p, X = x.p, Y = y.p, Dh = d.p, U = u.p, C = cand.p
        let LX = lx.p, LY = ly.p
        let cs = cellStart.p, ci = cellItems.p
        let cX = cellsX, cY = cellsY, cw = cellW, ch = cellH
        let allCols = cX <= 3, allRows = cY <= 3
        let watch = watchIndex
        let wbuf = watchInputs.p
        let chunks = chunkCount
        let per = (n + chunks - 1) / chunks
        let counts = checks.p
        let twoPi = 2 * Float.pi

        // Phase 1 (all cores): sense the nearest light, run the brain, steer and swim.
        let body: (Int) -> Void = { chunk in
            let lo = chunk * per
            let hi = min(n, lo + per)
            var scanned = 0
            if lo < hi {
                for i in lo..<hi {
                    let a = G + i * Brain.genes
                    let r = 35 + 200 * a[1]
                    var best = r * r
                    var b: Int32 = -1
                    var bx: Float = 0, by: Float = 0
                    let sx = X[i], sy = Y[i]
                    let gx = min(cX - 1, Int(sx / cw))
                    let gy = min(cY - 1, Int(sy / ch))
                    let rowN = allRows ? cY : 3
                    let colN = allCols ? cX : 3
                    for rr in 0..<rowN {
                        var row = allRows ? rr : gy + rr - 1
                        if row < 0 { row += cY } else if row >= cY { row -= cY }
                        for cc in 0..<colN {
                            var col = allCols ? cc : gx + cc - 1
                            if col < 0 { col += cX } else if col >= cX { col -= cX }
                            let cell = row * cX + col
                            let s0 = Int(cs[cell]), s1 = Int(cs[cell + 1])
                            scanned += s1 - s0
                            var q = s0
                            while q < s1 {
                                let j = Int(ci[q])
                                var dx = LX[j] - sx
                                if dx > W * 0.5 { dx -= W } else if dx < -W * 0.5 { dx += W }
                                var dy = LY[j] - sy
                                if dy > H * 0.5 { dy -= H } else if dy < -H * 0.5 { dy += H }
                                let dd = dx * dx + dy * dy
                                if dd < best { best = dd; b = Int32(j); bx = dx; by = dy }
                                q += 1
                            }
                        }
                    }

                    var L: Float = 0, F: Float = 0
                    if b >= 0 {
                        let angle = atan2f(by, bx) - Dh[i]
                        L = sinf(angle); F = cosf(angle)
                    }
                    let D = 1 - best.squareRoot() / r
                    let prev = U[i]
                    if i == watch { wbuf[0] = L; wbuf[1] = F; wbuf[2] = D; wbuf[3] = prev }

                    var v = a[26]
                    var j = 2
                    while j < 26 {
                        v += a[j + 5] * tanhf(a[j] * L + a[j + 1] * F + a[j + 2] * D + a[j + 3] * prev + a[j + 4])
                        j += 6
                    }
                    let out = tanhf(v)
                    U[i] = out
                    var hd = Dh[i] + 0.23 * out
                    if hd > Float.pi { hd -= twoPi } else if hd < -Float.pi { hd += twoPi }
                    Dh[i] = hd

                    let speed = 0.65 + 2.1 * a[0]
                    var nx = sx + speed * cosf(hd)
                    var ny = sy + speed * sinf(hd)
                    if nx >= W { nx -= W } else if nx < 0 { nx += W }
                    if ny >= H { ny -= H } else if ny < 0 { ny += H }
                    if !(nx < W) { nx = 0 }
                    if !(ny < H) { ny = 0 }
                    X[i] = nx; Y[i] = ny

                    // Collection uses the pre-move distance, as in the web engine (8 units).
                    C[i] = (b >= 0 && best < 64) ? b : -1
                }
            }
            counts[chunk] = scanned
        }

        if chunks == 1 { body(0) } else { DispatchQueue.concurrentPerform(iterations: chunks, execute: body) }

        var total = 0
        for c in 0..<chunks { total += counts[c] }
        lastChecks = total

        // Phase 2 (one core, swimmer order): award each light to the first swimmer that reached it.
        eaten.removeAll(keepingCapacity: true)
        for i in 0..<n {
            let b = Int(C[i])
            if b >= 0 && taken[b] == 0 {
                taken[b] = 1
                k[i] += 1
                eaten.append(b)
                if events.count < 512 {
                    events.append(SimEvent(kind: .catchSpark, pos: SIMD2(lx[b], ly[b]), hue: familyHue(fam[i])))
                }
            }
        }
        if !eaten.isEmpty {
            for b in eaten {
                taken[b] = 0
                let (px, py) = spawnLight()
                lx[b] = px; ly[b] = py
            }
            rebuildGrid()
        }

        t += 1
        if t >= World.ticksPerGeneration { nextGeneration() }
    }

    // MARK: Evolution

    @inline(__always) private func score(_ i: Int) -> Float {
        let a0 = genome[i * Brain.genes]
        return Float(k[i]) - 1.6 * a0 * a0
    }

    func familyCount() -> Int {
        let seen = Buf<UInt8>(n, 0)
        var count = 0
        for i in 0..<n {
            let f = Int(fam[i])
            if f >= 0 && f < n && seen[f] == 0 { seen[f] = 1; count += 1 }
        }
        return count
    }

    func topFamilies(_ limit: Int) -> [(family: Int32, count: Int)] {
        var counts = [Int](repeating: 0, count: n)
        for i in 0..<n {
            let f = Int(fam[i])
            if f >= 0 && f < n { counts[f] += 1 }
        }
        var out: [(Int32, Int)] = []
        for (f, c) in counts.enumerated() where c > 0 { out.append((Int32(f), c)) }
        out.sort { $0.1 > $1.1 }
        return Array(out.prefix(limit)).map { (family: $0.0, count: $0.1) }
    }

    private func currentStats() -> GenStats {
        var catches = 0, best = 0
        var speed: Double = 0, vision: Double = 0
        for i in 0..<n {
            let c = Int(k[i])
            catches += c
            best = max(best, c)
            speed += Double(0.65 + 2.1 * genome[i * Brain.genes])
            vision += Double(35 + 200 * genome[i * Brain.genes + 1])
        }
        let dn = Double(n)
        return GenStats(g: g, meanCatch: Double(catches) / dn, bestCatch: best, families: familyCount(),
                        meanSpeed: speed / dn, meanVision: vision / dn, intervened: intervened)
    }

    private func nextGeneration() {
        let stats = currentStats()
        history.append(stats)
        if history.count > 5000 { history.removeFirst(history.count - 5000) }

        var scores = [Float](repeating: 0, count: n)
        for i in 0..<n { scores[i] = score(i) }

        let newGenome = Buf<Float>(n * Brain.genes, 0)
        let newFam = Buf<Int32>(n, 0)
        let newParent = Buf<UInt32>(n, 0)
        let m = config.mutation
        let crossover = config.selection == .crossover

        func tournament() -> Int {
            var p = rng.below(n)
            for _ in 0..<3 {
                let q = rng.below(n)
                if scores[q] > scores[p] { p = q }
            }
            return p
        }

        for c in 0..<n {
            let p = tournament()
            let dst = newGenome.p + c * Brain.genes
            let src = genome.p + p * Brain.genes
            if crossover {
                let q = tournament()
                let src2 = genome.p + q * Brain.genes
                for j in 0..<Brain.genes { dst[j] = rng.unit() < 0.5 ? src[j] : src2[j] }
            } else {
                for j in 0..<Brain.genes { dst[j] = src[j] }
            }
            for j in 0..<Brain.genes {
                guard rng.unit() * 100 < m else { continue }
                let trait = j < 2
                let delta = (rng.unit() + rng.unit() - 1) * (trait ? 0.23 : 0.7)
                dst[j] = min(trait ? 1 : 4, max(trait ? 0 : -4, dst[j] + delta))
            }
            newFam[c] = fam[p]
            newParent[c] = genBaseUid + UInt32(p)
            x[c] = rng.unit() * width
            y[c] = rng.unit() * height
            d[c] = rng.unit() * 6
            u[c] = 0
        }
        for i in 0..<n { k[i] = 0 }
        genome = newGenome
        fam = newFam
        parent = newParent

        g += 1
        t = 0
        genBaseUid = nextUid
        nextUid &+= UInt32(n)
        intervened = false
        rescatter()

        let after = familyCount()
        if after < stats.families { note("\(after.formatted()) founding families remain") }
    }

    func children(of uid: UInt32) -> [Int] {
        var out: [Int] = []
        for i in 0..<n where parent[i] == uid { out.append(i) }
        return out
    }

    // MARK: Interventions

    func note(_ text: String) {
        notes.insert("G\(g) · \(text)", at: 0)
        if notes.count > 30 { notes.removeLast(notes.count - 30) }
    }

    func apply(habitat: Habitat, density: Int, mutation: Float) {
        let rescatterNeeded = habitat != config.habitat || density != config.density
        guard rescatterNeeded || mutation != config.mutation else { return }
        config.habitat = habitat
        config.density = max(15, min(160, density))
        config.mutation = max(0, min(50, mutation))
        if rescatterNeeded { rescatter() }
        intervened = true
        note("\(habitat.rawValue), \(config.density) lights, \(Int(config.mutation))% mutation")
    }

    func apply(selection: Selection) {
        guard selection != config.selection else { return }
        config.selection = selection
        intervened = true
        note("Selection: \(selection.rawValue)")
    }

    /// Tap on open water: replace the first lights with a cluster here (15 per 160 swimmers).
    func dropLights(at p: SIMD2<Float>) {
        let count = min(lightCount, 15 * max(1, n / 160))
        let spread = 60 * max(1, scale * 0.5)
        for j in 0..<count {
            lx[j] = wrapInto(p.x + rng.unit() * spread - spread / 2, width)
            ly[j] = wrapInto(p.y + rng.unit() * spread - spread / 2, height)
        }
        rebuildGrid()
        intervened = true
        events.append(SimEvent(kind: .drop, pos: p, hue: 0.12))
        note("dropped \(count) lights at \(Int(p.x)), \(Int(p.y))")
    }

    func nearestSwimmer(to p: SIMD2<Float>, within radius: Float) -> Int? {
        var best = radius * radius
        var found: Int?
        for i in 0..<n {
            let dx = wrapDelta(x[i] - p.x, width), dy = wrapDelta(y[i] - p.y, height)
            let dd = dx * dx + dy * dy
            if dd < best { best = dd; found = i }
        }
        return found
    }

    // MARK: Engine protocol

    func advance(maxTicks: Int, deadline: Double) -> Int {
        let startGen = g
        var ran = 0
        while ran < maxTicks {
            tick()
            ran += 1
            if g != startGen || CACurrentMediaTime() >= deadline { break }
        }
        return ran
    }

    func takeEvents() -> [SimEvent] {
        let e = events
        events.removeAll(keepingCapacity: true)
        return e
    }

    func renderPayload(focusFamily: Int32?) -> (fish: InstanceSource<FishInstance>, lights: InstanceSource<LightInstance>) {
        let fish = fishInstances(focusFamily: focusFamily, previous: lastFishGeneration == g ? lastFish : nil)
        lastFish = fish
        lastFishGeneration = g
        return (.array(fish), .array(lightInstances()))
    }

    func swimmer(_ i: Int) -> SwimmerInfo {
        SwimmerInfo(pos: SIMD2(x[i], y[i]),
                    genome: Array(UnsafeBufferPointer(start: genome.p + i * Brain.genes, count: Brain.genes)),
                    catches: Int(k[i]), family: fam[i], parent: parent[i],
                    inputs: i == watchIndex ? watchInputs.array : [0, 0, 0, 0])
    }

    // MARK: Snapshot for the renderer

    /// `previous` is the last snapshot; it supplies the glide-from positions when it is the same generation.
    func fishInstances(focusFamily: Int32?, previous: [FishInstance]?) -> [FishInstance] {
        var out = [FishInstance]()
        out.reserveCapacity(n)
        let prev = (previous?.count == n) ? previous : nil
        for i in 0..<n {
            let a0 = genome[i * Brain.genes]
            let f = fam[i]
            let dim: Float = (focusFamily == nil || focusFamily == f) ? 1 : 0.18
            let pos = SIMD2(x[i], y[i])
            out.append(FishInstance(pos: pos, heading: d[i], hue: familyHue(f),
                                    turn: u[i], speed: a0, phase: Float(i % 97) * 0.37, dim: dim,
                                    prev: prev?[i].pos ?? pos))
        }
        return out
    }

    func lightInstances() -> [LightInstance] {
        var out = [LightInstance]()
        out.reserveCapacity(lightCount)
        for j in 0..<lightCount {
            out.append(LightInstance(pos: SIMD2(lx[j], ly[j]), phase: Float(j % 31) * 0.71))
        }
        return out
    }

    // MARK: Saving

    func save() -> WorldSave {
        WorldSave(version: WorldSave.currentVersion, config: config, g: g, t: t, rng: rng,
                  nextUid: nextUid, genBaseUid: genBaseUid,
                  genome: genome.array, x: x.array, y: y.array, d: d.array, u: u.array,
                  k: k.array, fam: fam.array, parent: parent.array,
                  lx: lx.array, ly: ly.array, history: history, notes: notes, intervened: intervened)
    }

    /// Restores a validated save. Throws without side effects if anything is inconsistent.
    convenience init(save s: WorldSave) throws {
        try s.validate()
        self.init(config: s.config)
        g = s.g; t = s.t; rng = s.rng
        nextUid = s.nextUid; genBaseUid = s.genBaseUid
        for i in 0..<(n * Brain.genes) { genome[i] = s.genome[i] }
        for i in 0..<n {
            x[i] = s.x[i]; y[i] = s.y[i]; d[i] = s.d[i]; u[i] = s.u[i]
            k[i] = s.k[i]; fam[i] = s.fam[i]; parent[i] = s.parent[i]
        }
        allocateLights(s.lx.count)
        for j in 0..<lightCount {
            lx[j] = wrapInto(s.lx[j], width)
            ly[j] = wrapInto(s.ly[j], height)
        }
        rebuildGrid()
        history = s.history
        notes = s.notes
        intervened = s.intervened
    }
}

struct WorldSave: Codable {
    static let currentVersion = 2

    var version: Int
    var config: WorldConfig
    var g: Int
    var t: Int
    var rng: SplitMix64
    var nextUid: UInt32
    var genBaseUid: UInt32
    var genome: [Float]
    var x: [Float]
    var y: [Float]
    var d: [Float]
    var u: [Float]
    var k: [Int32]
    var fam: [Int32]
    var parent: [UInt32]
    var lx: [Float]
    var ly: [Float]
    var history: [GenStats]
    var notes: [String]
    var intervened: Bool

    struct Invalid: LocalizedError {
        var reason: String
        var errorDescription: String? { "This world file can't be opened: \(reason)." }
    }

    func validate() throws {
        let n = config.population
        guard version >= 1 && version <= WorldSave.currentVersion else { throw Invalid(reason: "unknown version \(version)") }
        guard n >= 16 && n <= 1_048_576 else { throw Invalid(reason: "population \(n) is out of range") }
        guard genome.count == n * Brain.genes else { throw Invalid(reason: "genome length doesn't match the population") }
        for arr in [x, y, d, u] where arr.count != n { throw Invalid(reason: "swimmer arrays have the wrong length") }
        guard k.count == n && fam.count == n && parent.count == n else { throw Invalid(reason: "swimmer arrays have the wrong length") }
        guard lx.count == ly.count && lx.count >= 15 && lx.count <= 2_000_000 else { throw Invalid(reason: "bad light list") }
        guard g >= 1 && t >= 0 && t < World.ticksPerGeneration else { throw Invalid(reason: "bad generation or tick") }
        for arr in [genome, x, y, d, u, lx, ly] where !arr.allSatisfy({ $0.isFinite }) { throw Invalid(reason: "it contains non-numbers") }
        for i in 0..<n where fam[i] < 0 || Int(fam[i]) >= n { throw Invalid(reason: "bad family id") }
        for i in 0..<n where k[i] < 0 { throw Invalid(reason: "negative catch count") }
    }
}
