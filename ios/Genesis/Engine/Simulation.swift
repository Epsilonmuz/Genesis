import Foundation
import QuartzCore

enum SimSpeed: Int, CaseIterable, Identifiable {
    case x1 = 1, x5 = 5, x20 = 20, x80 = 80, max = 0
    var id: Int { rawValue }
    var label: String { self == .max ? "MAX" : "\(rawValue)×" }
}

struct RenderSnapshot {
    var fish: InstanceSource<FishInstance>
    var lights: InstanceSource<LightInstance>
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

/// Owns the engine (CPU or GPU) and the simulation thread, and hands snapshots to the renderer and the UI.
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
    @Published private(set) var engineName = ""
    @Published private(set) var thermal = "Normal"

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
    private var world: SimEngine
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
    private var lastFamilyPush: Double = 0
    private var lastAutosave = CACurrentMediaTime()
    private var lastHistoryCount = -1
    private var lastNotesTop = ""
    private var statStart = CACurrentMediaTime()
    private var statTicks = 0
    private var statTime: Double = 0
    private var statChecks = 0
    private var lastPublish: Double = 0
    private var hotWarned = false

    // MARK: Renderer handoff
    private let lock = NSLock()
    private var latest: RenderSnapshot?
    private var pendingEvents: [SimEvent] = []

    private let saveQueue = DispatchQueue(label: "epsilon.genesis.save", qos: .utility)

    private static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    static var saveURL: URL { documents.appendingPathComponent("Genesis World.genesis") }
    private static var legacySaveURL: URL { documents.appendingPathComponent("Genesis World.json") }

    /// `-GenesisSmokeTest <population>`: start a fresh seeded world at MAX speed and write
    /// Documents/smoke.json after 20 s. Used by the GitHub simulator check.
    private static var smokePopulation: Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-GenesisSmokeTest"), i + 1 < args.count else { return nil }
        return Int(args[i + 1])
    }
    private var totalTicks = 0

    init() {
        let smoke = Simulation.smokePopulation
        trace("launch, smoke test: \(smoke.map(String.init) ?? "no")")
        let loaded: (SimEngine, String?)
        if let pop = smoke {
            var c = WorldConfig(seed: 42)
            c.population = pop
            loaded = (Engines.make(c), nil)
        } else {
            loaded = Simulation.loadOrCreate()
        }
        let (w, startNote) = loaded
        trace("engine ready: \(w.engineName), \(w.n) swimmers, generation \(w.g)")
        world = w
        lastGeneration = w.g
        config = w.config
        lastSeed = w.config.seed
        population = w.n
        engineName = w.engineName
        banner = startNote
        publishRender()
        start()
        if smoke != nil {
            speed = .max
            simSpeed = 0
            let began = CACurrentMediaTime()
            queue.asyncAfter(deadline: .now() + 20) { self.writeSmokeReport(began: began) }
        }
    }

    private func writeSmokeReport(began: Double) {
        let elapsed = CACurrentMediaTime() - began
        let last = world.history.last
        let report: [String: Any] = [
            "engine": world.engineName,
            "population": world.n,
            "generation": world.g,
            "tick": world.t,
            "ticks": totalTicks,
            "seconds": elapsed,
            "ticksPerSecond": Double(totalTicks) / max(0.001, elapsed),
            "brainsPerSecond": Double(totalTicks) * Double(world.n) / max(0.001, elapsed),
            "lastMeanCatch": last?.meanCatch ?? -1,
            "lastBestCatch": last?.bestCatch ?? -1,
            "families": world.familyCount(),
            "cores": cores
        ]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: Simulation.documents.appendingPathComponent("smoke.json"), options: .atomic)
            trace("smoke report: \(String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\n", with: " "))")
        }
    }

    private static func loadOrCreate() -> (SimEngine, String?) {
        let fresh = { Engines.make(WorldConfig(seed: SplitMix64.randomSeed())) }
        let url = FileManager.default.fileExists(atPath: saveURL.path) ? saveURL : legacySaveURL
        guard let data = try? Data(contentsOf: url) else { return (fresh(), nil) }
        do {
            return (try Engines.load(try SaveFile.decode(data)), nil)
        } catch {
            let backup = documents.appendingPathComponent("Genesis World (unreadable).\(url.pathExtension)")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.copyItem(at: url, to: backup)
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

        // Ease off when the phone gets hot (the 17 Pro's vapor chamber delays this, but MAX can still get there).
        let heat = ProcessInfo.processInfo.thermalState
        var budget = 0.0065
        if heat == .serious { budget = 0.004 } else if heat == .critical { budget = 0.002 }
        let deadline = now + budget
        var ran = 0

        if simRunning {
            var want: Int
            if simSpeed == 0 {
                want = Int.max
            } else {
                credit = min(credit + dt * 30 * Double(simSpeed), 100)
                want = Int(credit)
            }
            while want > 0 && CACurrentMediaTime() < deadline {
                let did = world.advance(maxTicks: want, deadline: deadline)
                if did == 0 { break }
                ran += did
                want -= did
                if simSpeed != 0 { credit -= Double(did) }
                statChecks += world.checksPerTick * did
                if world.g != lastGeneration { generationEnded() }
            }
        } else {
            credit = 0
        }

        if ran > 0 {
            totalTicks += ran
            statTicks += ran
            statTime += CACurrentMediaTime() - now
        }
        if dirty || (ran > 0 && now - lastPublish > 1.0 / 65) {
            publishRender()
            lastPublish = now
            dirty = false
        }
        if now - lastUIPush > 0.2 {
            lastUIPush = now
            pushUI(now: now, heat: heat)
        }
        let autosaveEvery: Double = world.n > 100_000 ? 120 : 30
        if now - lastAutosave > autosaveEvery {
            lastAutosave = now
            autosave()
        }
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
            let s = world.swimmer(i)
            selPos = s.pos
            vision = 35 + 200 * s.genome[1]
            hue = familyHue(s.family)
        }
        let payload = world.renderPayload(focusFamily: simFocus)
        let snap = RenderSnapshot(fish: payload.fish, lights: payload.lights,
                                  worldSize: SIMD2(world.width, world.height),
                                  selectedPos: selPos, selectedVision: vision, selectedHue: hue)
        let events = world.takeEvents()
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

    private func pushUI(now: Double, heat: ProcessInfo.ThermalState) {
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
        let name = world.engineName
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
        // Family tallies scan every swimmer, so big worlds refresh them less often.
        var fams: [FamilyShare]?
        var famCount: Int?
        if now - lastFamilyPush > (n > 100_000 ? 1.5 : 0.2) {
            lastFamilyPush = now
            fams = world.topFamilies(8).map { FamilyShare(family: $0.family, count: $0.count) }
            famCount = world.familyCount()
        }
        var newCard: FishCard?
        if let i = selectedIndex, let uid = selected {
            let s = world.swimmer(i)
            let a = s.genome
            newCard = FishCard(uid: uid, parent: s.parent, family: s.family, generation: g,
                               catches: s.catches, score: Float(s.catches) - 1.6 * a[0] * a[0],
                               speed: 0.65 + 2.1 * a[0], vision: 35 + 200 * a[1], genome: a,
                               inputs: s.inputs)
        }
        let heatText: String
        switch heat {
        case .nominal: heatText = "Normal"
        case .fair: heatText = "Warm"
        case .serious: heatText = "Hot · easing off"
        case .critical: heatText = "Very hot · slowed"
        @unknown default: heatText = "Unknown"
        }
        let warn = (heat == .serious || heat == .critical) && !hotWarned
        if warn { hotWarned = true }
        if heat == .nominal { hotWarned = false }
        post {
            self.generation = g
            self.tickInGeneration = t
            self.population = n
            self.engineName = name
            self.thermal = heatText
            if self.config != cfg { self.config = cfg }
            if let tps { self.ticksPerSecond = tps }
            if let ms { self.msPerTick = ms }
            if let cps { self.checksPerSecond = cps }
            if let hist { self.history = hist }
            if let newNotes { self.notes = newNotes }
            if let fams, self.families != fams { self.families = fams }
            if let famCount { self.familyCount = famCount }
            if self.card != newCard { self.card = newCard }
            if warn { self.banner = "The phone is getting hot, so Genesis is easing off the speed." }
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
            while self.world.g == g && guardTicks <= World.ticksPerGeneration {
                let did = self.world.advance(maxTicks: World.ticksPerGeneration, deadline: .infinity)
                if did == 0 { break }
                guardTicks += did
            }
            if self.world.g != self.lastGeneration { self.generationEnded() }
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
            self.install(Engines.make(cfg))
        }
    }

    private func install(_ w: SimEngine) {
        world = w
        selected = nil
        lastGeneration = w.g
        lastHistoryCount = -1
        lastNotesTop = "\u{0}"
        lastFamilyPush = 0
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
            guard data.count < 400_000_000 else { throw WorldSave.Invalid(reason: "the file is too large") }
            let w = try Engines.load(try SaveFile.decode(data))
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
                let data = try SaveFile.encode(save)
                try data.write(to: Simulation.saveURL, options: .atomic)
                try? FileManager.default.removeItem(at: Simulation.legacySaveURL)
                let time = Date().formatted(date: .omitted, time: .shortened)
                let size = ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
                self.post { self.saveStatus = "Saved on this iPhone at \(time) · \(size)" }
            } catch {
                self.post { self.saveStatus = "Couldn't save: \(error.localizedDescription)" }
            }
        }
    }
}
