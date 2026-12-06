import Foundation
import Metal

/// Where the renderer gets its instances: a Swift array (CPU engine) or a GPU buffer the
/// simulation already filled (GPU engine, zero copy).
enum InstanceSource<T> {
    case array([T])
    case buffer(MTLBuffer, Int)

    var count: Int {
        switch self {
        case .array(let a): return a.count
        case .buffer(_, let n): return n
        }
    }
}

struct SwimmerInfo {
    var pos: SIMD2<Float>
    var genome: [Float]
    var catches: Int
    var family: Int32
    var parent: UInt32
    var inputs: [Float]
}

/// What the Simulation needs from an engine. `World` runs on the CPU cores, `GPUWorld` on the GPU.
protocol SimEngine: AnyObject {
    var config: WorldConfig { get }
    var n: Int { get }
    var width: Float { get }
    var height: Float { get }
    var g: Int { get }
    var t: Int { get }
    var genBaseUid: UInt32 { get }
    var history: [GenStats] { get }
    var notes: [String] { get }
    var checksPerTick: Int { get }
    var watchIndex: Int { get set }
    var engineName: String { get }

    /// Runs up to `maxTicks`, stopping early at `deadline` (CACurrentMediaTime) or right after a
    /// generation ends. Returns the ticks run.
    func advance(maxTicks: Int, deadline: Double) -> Int
    func takeEvents() -> [SimEvent]
    func renderPayload(focusFamily: Int32?) -> (fish: InstanceSource<FishInstance>, lights: InstanceSource<LightInstance>)
    func swimmer(_ i: Int) -> SwimmerInfo
    func children(of uid: UInt32) -> [Int]
    func familyCount() -> Int
    func topFamilies(_ limit: Int) -> [(family: Int32, count: Int)]
    func nearestSwimmer(to p: SIMD2<Float>, within radius: Float) -> Int?
    func dropLights(at p: SIMD2<Float>)
    func apply(habitat: Habitat, density: Int, mutation: Float)
    func apply(selection: Selection)
    func save() -> WorldSave
}

extension SimEngine {
    var uidRange: Range<UInt32> { genBaseUid..<(genBaseUid + UInt32(n)) }
}

enum Engines {
    /// Populations from here up run on the GPU.
    static let gpuThreshold = 65_536

    static var gpuAvailable: Bool { MTLCreateSystemDefaultDevice() != nil }

    static func make(_ config: WorldConfig) -> SimEngine {
        if config.population >= gpuThreshold, let w = GPUWorld(config: config) { return w }
        var c = config
        c.population = min(c.population, 16_384)
        return World(config: c)
    }

    static func load(_ save: WorldSave) throws -> SimEngine {
        if save.config.population >= gpuThreshold {
            guard let w = try GPUWorld(save: save) else { throw WorldSave.Invalid(reason: "this world needs the GPU engine") }
            return w
        }
        return try World(save: save)
    }
}
