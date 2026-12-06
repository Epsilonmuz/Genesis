import Foundation
import QuartzCore

enum SimSpeed: Int, CaseIterable, Identifiable {
    case x1 = 1, x5 = 5, x20 = 20, x80 = 80, max = 0
    var id: Int { rawValue }
    var label: String { self == .max ? "MAX" : "\(rawValue)×" }
}

struct RenderSnapshot {
    var fish: [FishInstance]
    var lights: [LightInstance]
    var worldSize: SIMD2<Float>
    var selectedPos: SIMD2<Float>?
    var selectedVision: Float
    var selectedHue: Float
}

struct FishCard: Equatable {
    var uid: UInt32
    var parent: UInt32
    var family: Int32
    var generation: Int
    var catches: Int
    var score: Float
    var speed: Float
    var vision: Float
    var genome: [Float]
    var inputs: [Float]
}

struct FamilyShare: Identifiable, Equatable {
    var family: Int32
    var count: Int
    var id: Int32 { family }
}

/// Owns the world and the simulation thread, and hands snapshots to the renderer and the UI.
final class Simulation: ObservableObject {
    // MARK: UI state (main thread only)
    @Published private(set) var generation = 1
    @Published private(set) var tickInGeneration = 0
    @Published private(set) var population = 0
    @Published private(set) var ticksPerSecond: Double = 0
    @Published private(set) var msPerTick: Double = 0
    @Published private(set) var checksPerSecond: Double = 0
    @Published private(set) var history: [GenStats] = []
    @Published private(set) var notes: [String] = []
    @Published private(set) var families: [FamilyShare] = []
    @Published private(set) var familyCount = 0
    @Published private(set) var card: FishCard?
    @Published private(set) var legacy: String?
    @Published private(set) var config = WorldConfig()
    @Published private(set) var saveStatus = "Not saved yet"
    @Published private(set) var banner: String?
    @Published private(set) var lastSeed: UInt64 = 1

    @Published var running = true {
        didSet { let v = running; queue.async { self.simRunning = v } }
    }
    @Published var speed: SimSpeed = .x1 {
        didSet { let v = speed.rawValue; queue.async { self.simSpeed = v } }
    }
    @Published var focusFamily: Int32? {
        didSet { let v = focusFamily; queue.async { self.simFocus = v; self.dirty = true } }
    }
    @Published var followLineage = true {
        didSet { let v = followLineage; queue.async { self.simFollowLineage = v } }
    }

    let cores = ProcessInfo.processInfo.activeProcessorCount
    var hasSelection: Bool { card != nil }

    // MARK: Simulation thread state
    private let queue = DispatchQueue(label: "epsilon.genesis.sim", qos: .userInteractive)
    private var world: World
    private var timer: DispatchSourceTimer?
    private var credit: Double = 0
    private var lastStep = CACurrentMediaTime()
    private var simRunning = true
    private var simSpeed = 1
    private var simFocus: Int32?
    private var simFollowLineage = true
    private var selected: UInt32?
    private var lastGeneration = 1
    private var dirty = true
    private var lastUIPush: Double = 0
    private var lastAutosave = CACurrentMediaTime()
    private var lastHistoryCount = -1
    private var lastNotesTop = ""
    private var statStart = CACurrentMediaTime()
    private var statTicks = 0
    private var statTime: Double = 0
    private var statChecks = 0
    private var lastPublish: Double = 0
    private var lastFish: [FishInstance]?
    private var lastFishGeneration = 0

    // MARK: Renderer handoff
    private let lock = NSLock()
    private var latest: RenderSnapshot?
    private var pendingEvents: [SimEvent] = []

    private let saveQueue = DispatchQueue(label: "epsilon.genesis.save", qos: .utility)

    static var saveURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Genesis World.json")
    }

    init() {
        let (w, startNote) = Simulation.loadOrCreate()
        world = w
        lastGeneration = w.g
        config = w.config
        lastSeed = w.config.seed
        population = w.n
        banner = startNote
        publishRender()
        start()
    }

    private static func loadOrCreate() -> (World, String?) {
        let fresh = { World(config: WorldConfig(seed: SplitMix64.randomSeed())) }
        guard let data = try? Data(contentsOf: saveURL) else { return (fresh(), nil) }
        do {
            let save = try JSONDecoder().decode(WorldSave.self, from: data)
            return (try World(save: save), nil)
        } catch {
            let backup = saveURL.deletingLastPathComponent().appendingPathComponent("Genesis World (unreadable).json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.copyItem(at: saveURL, to: backup)
            return (fresh(), "The saved world couldn't be read, so a new one started. The old file was kept as a backup.")
        }
    }

    deinit { timer?.cancel() }

    private func start() {
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(8), leeway: .milliseconds(1))
        t.setEventHandler { [weak self] in self?.step() }
        timer = t
        t.resume()
    }

    // MARK: The loop (sim thread)

    private func step() {
        let now = CACurrentMediaTime()
        let dt = min(0.1, now - lastStep)
        lastStep = now
        let budget = 0.0065
        var ran = 0
        let begin = CACurrentMediaTime()

        if simRunning {
            if simSpeed == 0 {
                repeat { tickOnce(); ran += 1 } while CACurrentMediaTime() - begin < budget
            } else {
                credit += dt * 30 * Double(simSpeed)
                while credit >= 1 && CACurrentMediaTime() - begin < budget {
                    tickOnce(); credit -= 1; ran += 1
                }
                credit = min(credit, 100)
            }
        } else {
            credit = 0
        }

        if ran > 0 {
            statTicks += ran
            statTime += CACurrentMediaTime() - begin
        }
        if dirty || (ran > 0 && now - lastPublish > 1.0 / 65) {
            publishRender()
            lastPublish = now
            dirty = false
        }
        if now - lastUIPush > 0.2 {
            lastUIPush = now
            pushUI(now: now)
        }
        if now - lastAutosave > 30 {
            lastAutosave = now
            autosave()
        }
    }

    private func tickOnce() {
        world.tick()
        statChecks += world.lastChecks
        if world.g != lastGeneration { generationEnded() }
    }

    private func generationEnded() {
        lastGeneration = world.g
        guard let sel = selected else { return }
        let kids = world.children(of: sel)
        let text = "Swimmer #\(sel) left \(kids.count) \(kids.count == 1 ? "child" : "children")"
        if simFollowLineage, let first = kids.first {
            let childUid = world.genBaseUid + UInt32(first)
            selected = childUid
            post { self.legacy = text + " · now following child #\(childUid)" }
        } else {
            selected = nil
            post { self.legacy = text + (kids.isEmpty ? " · its branch ends here" : "") }
        }
    }

    private var selectedIndex: Int? {
        guard let sel = selected, world.uidRange.contains(sel) else { return nil }
        return Int(sel - world.genBaseUid)
    }

    private func publishRender() {
        let idx = selectedIndex
        world.watchIndex = idx ?? -1
        var selPos: SIMD2<Float>?
        var vision: Float = 0
        var hue: Float = 0
        if let i = idx {
            selPos = SIMD2(world.x[i], world.y[i])
            vision = 35 + 200 * world.genome[i * Brain.genes + 1]
            hue = familyHue(world.fam[i])
        }
        let fish = world.fishInstances(focusFamily: simFocus,
                                       previous: lastFishGeneration == world.g ? lastFish : nil)
        lastFish = fish
        lastFishGeneration = world.g
        let snap = RenderSnapshot(fish: fish,
                                  lights: world.lightInstances(),
                                  worldSize: SIMD2(world.width, world.height),
                                  selectedPos: selPos, selectedVision: vision, selectedHue: hue)
        let events = world.events
        world.events.removeAll(keepingCapacity: true)
        lock.lock()
        latest = snap
        pendingEvents.append(contentsOf: events.prefix(max(0, 256 - pendingEvents.count)))
        lock.unlock()
    }

    /// Called by the renderer every frame.
    func takeSnapshot() -> (RenderSnapshot?, [SimEvent]) {
        lock.lock()
        let s = latest
        let e = pendingEvents
        pendingEvents.removeAll(keepingCapacity: true)
        lock.unlock()
        return (s, e)
    }

    private func pushUI(now: Double) {
        let window = now - statStart
        var tps: Double?, ms: Double?, cps: Double?
        if window >= 0.5 {
            tps = Double(statTicks) / window
            ms = statTicks > 0 ? statTime / Double(statTicks) * 1000 : 0
            cps = Double(statChecks) / window
            statStart = now; statTicks = 0; statTime = 0; statChecks = 0
        }
        let g = world.g, t = world.t, n = world.n
        let cfg = world.config
        var hist: [GenStats]?
        if world.history.count != lastHistoryCount {
            lastHistoryCount = world.history.count
            hist = world.history
        }
        var newNotes: [String]?
        if world.notes.first != lastNotesTop || world.notes.isEmpty {
            lastNotesTop = world.notes.first ?? ""
            newNotes = world.notes
        }
        let fams = world.topFamilies(8).map { FamilyShare(family: $0.family, count: $0.count) }
        let famCount = world.familyCount()
        var newCard: FishCard?
        if let i = selectedIndex, let uid = selected {
            let a = Array(UnsafeBufferPointer(start: world.genome.p + i * Brain.genes, count: Brain.genes))
            newCard = FishCard(uid: uid, parent: world.parent[i], family: world.fam[i], generation: g,
                               catches: Int(world.k[i]), score: Float(world.k[i]) - 1.6 * a[0] * a[0],
                               speed: 0.65 + 2.1 * a[0], vision: 35 + 200 * a[1], genome: a,
                               inputs: world.watchInputs.array)
        }
        post {
            self.generation = g
            self.tickInGeneration = t
            self.population = n
            if self.config != cfg { self.config = cfg }
            if let tps { self.ticksPerSecond = tps }
            if let ms { self.msPerTick = ms }
            if let cps { self.checksPerSecond = cps }
            if let hist { self.history = hist }
            if let newNotes { self.notes = newNotes }
            if self.families != fams { self.families = fams }
            self.familyCount = famCount
            if self.card != newCard { self.card = newCard }
        }
    }

    private func post(_ block: @escaping () -> Void) {
        DispatchQueue.main.async(execute: block)
    }

    // MARK: Commands from the UI (main thread)

    func stepGeneration() {
        running = false
        queue.async {
            let g = self.world.g
            var guardTicks = 0
            while self.world.g == g && guardTicks < World.ticksPerGeneration + 1 {
                self.tickOnce(); guardTicks += 1
            }
            self.dirty = true
            self.lastUIPush = 0
        }
    }

    /// A tap in the tank: select the nearest swimmer, or drop lights on open water.
    func tap(at p: SIMD2<Float>, radius: Float) {
        queue.async {
            if let i = self.world.nearestSwimmer(to: p, within: radius) {
                self.selected = self.world.genBaseUid + UInt32(i)
                self.post { self.legacy = nil }
            } else {
                self.world.dropLights(at: p)
            }
            self.dirty = true
            self.lastUIPush = 0
        }
    }

    func deselect() {
        card = nil
        queue.async { self.selected = nil; self.dirty = true }
    }

    func dismissLegacy() { legacy = nil }
    func dismissBanner() { banner = nil }

    func applyLive(habitat: Habitat, density: Int, mutation: Float, selection: Selection) {
        queue.async {
            self.world.apply(habitat: habitat, density: density, mutation: mutation)
            self.world.apply(selection: selection)
            self.dirty = true
            self.lastUIPush = 0
        }
    }

    func newWorld(_ cfg: WorldConfig) {
        card = nil
        focusFamily = nil
        queue.async {
            self.install(World(config: cfg))
        }
    }

    private func install(_ w: World) {
        world = w
        lastFish = nil
        selected = nil
        lastGeneration = w.g
        lastHistoryCount = -1
        lastNotesTop = "\u{0}"
        credit = 0
        dirty = true
        lastUIPush = 0
        let seed = w.config.seed
        post { self.lastSeed = seed; self.card = nil; self.legacy = nil }
        autosave()
    }

    func importWorld(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard data.count < 200_000_000 else { throw WorldSave.Invalid(reason: "the file is too large") }
            let save: WorldSave
            if WebImport.looksLikeWebSave(data) {
                save = try WebImport.convert(data)
            } else {
                save = try JSONDecoder().decode(WorldSave.self, from: data)
            }
            let w = try World(save: save)
            running = false
            queue.async { self.install(w) }
            banner = "World imported · paused so you can look around"
        } catch {
            banner = (error as? LocalizedError)?.errorDescription ?? "That file isn't a Genesis world. Your current world is unchanged."
        }
    }

    // MARK: Saving

    func saveNow() { queue.async { self.autosave() } }

    private func autosave() {
        let save = world.save()
        saveQueue.async {
            do {
                let data = try JSONEncoder().encode(save)
                try data.write(to: Simulation.saveURL, options: .atomic)
                let time = Date().formatted(date: .omitted, time: .shortened)
                self.post { self.saveStatus = "Saved on this iPhone at \(time)" }
            } catch {
                self.post { self.saveStatus = "Couldn't save: \(error.localizedDescription)" }
            }
        }
    }
}
