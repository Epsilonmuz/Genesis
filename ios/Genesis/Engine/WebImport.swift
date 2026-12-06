import Foundation

/// Opens a world downloaded from the Genesis web page ({s, H} JSON, 160 swimmers, 900×600 tank).
/// The web page used Math.random, so the imported world gets a fresh seed from here on.
enum WebImport {
    private struct WebFish: Decodable {
        var a: [Double]
        var f: Double
        var x: Double
        var y: Double
        var d: Double
        var u: Double
        var k: Double
    }

    private struct WebLight: Decodable {
        var x: Double
        var y: Double
    }

    private struct WebState: Decodable {
        var g: Double
        var t: Double
        var m: Double?
        var n: Double?
        var w: String?
        var p: [WebFish]
        var l: [WebLight]
        var notes: [String]?
    }

    private struct WebSave: Decodable {
        var s: WebState
        var H: [WebState]?
    }

    static func looksLikeWebSave(_ data: Data) -> Bool {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return obj["s"] != nil
    }

    static func convert(_ data: Data) throws -> WorldSave {
        let web: WebSave
        do { web = try JSONDecoder().decode(WebSave.self, from: data) } catch {
            throw WorldSave.Invalid(reason: "it isn't a Genesis web save")
        }
        let s = web.s
        let n = s.p.count
        guard n >= 16 else { throw WorldSave.Invalid(reason: "it has only \(n) swimmers") }
        guard s.p.allSatisfy({ $0.a.count == Brain.genes }) else { throw WorldSave.Invalid(reason: "a swimmer has the wrong number of genes") }

        var config = WorldConfig()
        config.population = n
        config.density = Int(s.n ?? 90)
        config.mutation = Float(s.m ?? 12)
        config.habitat = Habitat(rawValue: s.w ?? "") ?? .scattered
        config.seed = SplitMix64.randomSeed()

        // The web tank is 900×600 for 160 swimmers. Scale positions if the count differs.
        let sc = Double((Float(n) / 160).squareRoot())
        let fams = s.p.map { Int32($0.f) }
        let remap = Dictionary(uniqueKeysWithValues: Array(Set(fams)).sorted().enumerated().map { ($1, Int32($0)) })

        var history: [GenStats] = []
        for h in web.H ?? [] where h.p.count > 0 {
            let catches = h.p.map(\.k)
            history.append(GenStats(g: Int(h.g),
                                    meanCatch: catches.reduce(0, +) / Double(catches.count),
                                    bestCatch: Int(catches.max() ?? 0),
                                    families: Set(h.p.map(\.f)).count,
                                    meanSpeed: h.p.map { 0.65 + 2.1 * ($0.a.first ?? 0) }.reduce(0, +) / Double(h.p.count),
                                    meanVision: h.p.map { 35 + 200 * ($0.a.count > 1 ? $0.a[1] : 0) }.reduce(0, +) / Double(h.p.count),
                                    intervened: false))
        }

        let save = WorldSave(
            version: WorldSave.currentVersion,
            config: config,
            g: max(1, Int(s.g)),
            t: min(World.ticksPerGeneration - 1, max(0, Int(s.t))),
            rng: SplitMix64(seed: config.seed),
            nextUid: 1 + UInt32(n),
            genBaseUid: 1,
            genome: s.p.flatMap { $0.a.map { Float($0) } },
            x: s.p.map { Float($0.x * sc) },
            y: s.p.map { Float($0.y * sc) },
            d: s.p.map { Float($0.d) },
            u: s.p.map { Float($0.u) },
            k: s.p.map { Int32(max(0, $0.k)) },
            fam: fams.allSatisfy({ $0 >= 0 && Int($0) < n }) ? fams : fams.map { remap[$0] ?? 0 },
            parent: Array(repeating: 0, count: n),
            lx: s.l.map { Float($0.x * sc) },
            ly: s.l.map { Float($0.y * sc) },
            history: history,
            notes: ["G\(Int(s.g)) · Imported from the Genesis web page"] + (s.notes ?? []),
            intervened: false)
        try save.validate()
        return save
    }
}
