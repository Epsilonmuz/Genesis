import Foundation

// MARK: - Seeded random numbers
// The whole engine draws from one SplitMix64 stream, and its state is saved with the world,
// so a world reloads and continues exactly. Rendering and UI never touch this stream.
struct SplitMix64: Codable, Equatable {
    var state: UInt64

    init(seed: UInt64) { state = seed }

    // Saved as text: JSON numbers can't carry a full 64-bit value safely.
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let text = try? c.decode(String.self), let v = UInt64(text) {
            state = v
        } else {
            state = try c.decode(UInt64.self)
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(String(state))
    }

    /// Seeds stay below 2^53 so they survive JSON and are easy to type.
    static let maxSeed: UInt64 = 9_007_199_254_740_991
    static func randomSeed() -> UInt64 { UInt64.random(in: 1...maxSeed) }

    @inline(__always) mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in [0, 1)
    @inline(__always) mutating func unit() -> Float {
        Float(next() >> 40) * (1.0 / 16_777_216.0)
    }

    /// Uniform integer in 0..<n
    @inline(__always) mutating func below(_ n: Int) -> Int {
        Int(next() % UInt64(max(1, n)))
    }
}

// MARK: - Raw buffers shared across CPU cores
// Plain manually allocated memory: every core writes only its own slice during the parallel
// phase, so there is no locking and no copy-on-write in the hot loop.
final class Buf<T> {
    let p: UnsafeMutablePointer<T>
    let count: Int

    init(_ count: Int, _ value: T) {
        self.count = count
        p = UnsafeMutablePointer<T>.allocate(capacity: max(count, 1))
        p.initialize(repeating: value, count: max(count, 1))
    }

    convenience init(_ values: [T], fill: T) {
        self.init(values.count, fill)
        for i in 0..<values.count { p[i] = values[i] }
    }

    deinit {
        p.deinitialize(count: max(count, 1))
        p.deallocate()
    }

    @inline(__always) subscript(i: Int) -> T {
        get { p[i] }
        set { p[i] = newValue }
    }

    var array: [T] { Array(UnsafeBufferPointer(start: p, count: count)) }
}

// MARK: - Settings
enum Habitat: String, CaseIterable, Codable, Identifiable {
    case scattered = "Scattered"
    case twoIslands = "Two islands"
    case movingOasis = "Moving oasis"
    var id: String { rawValue }
}

enum Selection: String, CaseIterable, Codable, Identifiable {
    case tournament = "Tournament"
    case crossover = "Crossover"
    var id: String { rawValue }
    var blurb: String {
        switch self {
        case .tournament: return "Best of 4 random parents, copied and mutated (the web version)."
        case .crossover: return "Two tournament winners mix their genes, then mutate."
        }
    }
}

struct WorldConfig: Codable, Equatable {
    var population: Int = 1024
    var density: Int = 90          // lights per 160 swimmers, same 15…160 range as the web slider
    var mutation: Float = 12       // percent chance per gene
    var habitat: Habitat = .scattered
    var selection: Selection = .tournament
    var seed: UInt64 = 1

    static let populations = [160, 1024, 4096, 16384, 65_536, 262_144, 1_048_576]
}

struct GenStats: Codable, Identifiable, Equatable {
    var g: Int
    var meanCatch: Double
    var bestCatch: Int
    var families: Int
    var meanSpeed: Double
    var meanVision: Double
    var intervened: Bool
    var id: Int { g }
}

/// What the Metal renderer reads. Layout matches `FishInstance` in Shaders.metal (40 bytes).
/// `prev` is the position at the previous snapshot, so the GPU can glide between sim ticks.
struct FishInstance {
    var pos: SIMD2<Float>
    var heading: Float
    var hue: Float
    var turn: Float
    var speed: Float
    var phase: Float
    var dim: Float
    var prev: SIMD2<Float>
}

/// Layout matches `LightInstance` in Shaders.metal (16 bytes).
struct LightInstance {
    var pos: SIMD2<Float>
    var phase: Float
    var pad: Float = 0
}

struct SimEvent {
    enum Kind { case catchSpark, drop }
    var kind: Kind
    var pos: SIMD2<Float>
    var hue: Float
}

@inline(__always) func familyHue(_ f: Int32) -> Float {
    let h = (Double(f) * 137.508).truncatingRemainder(dividingBy: 360)
    return Float(h / 360)
}

@inline(__always) func wrapDelta(_ v: Float, _ w: Float) -> Float {
    v > w * 0.5 ? v - w : (v < -w * 0.5 ? v + w : v)
}

@inline(__always) func wrapInto(_ v: Float, _ w: Float) -> Float {
    let r = v.truncatingRemainder(dividingBy: w)
    return r < 0 ? r + w : r
}

/// The tiny brain, exactly as in the web engine:
/// four tanh units, each reads (side, ahead, near, previous turn) + bias, scaled by a gain gene.
enum Brain {
    static let genes = 27

    struct Activity {
        var inputs: [Float]      // side, ahead, near, turn
        var hidden: [Float]      // 4 tanh units (before gain)
        var output: Float
    }

    static func evaluate(_ a: UnsafePointer<Float>, side L: Float, ahead F: Float, near D: Float, turn u: Float) -> Activity {
        var v = a[26]
        var hidden: [Float] = []
        var j = 2
        while j < 26 {
            let h = tanhf(a[j] * L + a[j + 1] * F + a[j + 2] * D + a[j + 3] * u + a[j + 4])
            hidden.append(h)
            v += a[j + 5] * h
            j += 6
        }
        return Activity(inputs: [L, F, D, u], hidden: hidden, output: tanhf(v))
    }
}

/// Console breadcrumbs (visible in Xcode and in the CI simulator logs).
/// Also appended to Documents/trace.txt so test runs can collect them.
private let traceLock = NSLock()
private let traceStart = Date()
func trace(_ text: String) {
    let line = String(format: "%7.2fs ", Date().timeIntervalSince(traceStart)) + text
    print("[Genesis] \(line)")
    traceLock.lock()
    defer { traceLock.unlock() }
    guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    let url = dir.appendingPathComponent("trace.txt")
    let data = Data((line + "\n").utf8)
    if let h = try? FileHandle(forWritingTo: url) {
        h.seekToEndOfFile()
        h.write(data)
        try? h.close()
    } else {
        try? data.write(to: url)
    }
}
