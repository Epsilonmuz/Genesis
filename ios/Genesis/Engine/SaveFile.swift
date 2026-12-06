import Foundation

/// Compact binary world file (.genesis): "GNSB", a JSON header with the small fields, then the big
/// arrays as raw little-endian numbers. A million-swimmer world is about 140 MB instead of ~1 GB of JSON.
/// Also reads the older JSON saves and Genesis web-page downloads.
enum SaveFile {
    private static let magic = Data("GNSB".utf8)

    private struct Header: Codable {
        var save: WorldSave
        var lightCount: Int
    }

    static func encode(_ s: WorldSave) throws -> Data {
        var head = s
        head.genome = []; head.x = []; head.y = []; head.d = []; head.u = []
        head.k = []; head.fam = []; head.parent = []; head.lx = []; head.ly = []
        let json = try JSONEncoder().encode(Header(save: head, lightCount: s.lx.count))

        var data = Data()
        let n = s.config.population
        data.reserveCapacity(json.count + 16 + n * (Brain.genes + 7) * 4 + s.lx.count * 8)
        data.append(magic)
        var len = UInt32(json.count).littleEndian
        withUnsafeBytes(of: &len) { data.append(contentsOf: $0) }
        data.append(json)
        func put<T>(_ a: [T]) { a.withUnsafeBufferPointer { data.append($0) } }
        put(s.genome); put(s.x); put(s.y); put(s.d); put(s.u)
        put(s.k); put(s.fam); put(s.parent); put(s.lx); put(s.ly)
        return data
    }

    static func decode(_ data: Data) throws -> WorldSave {
        if data.count >= 4 && data.prefix(4) == magic { return try decodeBinary(data) }
        if WebImport.looksLikeWebSave(data) { return try WebImport.convert(data) }
        do {
            let s = try JSONDecoder().decode(WorldSave.self, from: data)
            try s.validate()
            return s
        } catch let e as WorldSave.Invalid {
            throw e
        } catch {
            throw WorldSave.Invalid(reason: "it isn't a Genesis world file")
        }
    }

    private static func decodeBinary(_ data: Data) throws -> WorldSave {
        var offset = 4
        func need(_ bytes: Int) throws {
            guard bytes >= 0, offset + bytes <= data.count else { throw WorldSave.Invalid(reason: "the file is cut short") }
        }
        try need(4)
        let len = data.withUnsafeBytes { raw -> UInt32 in
            var v: UInt32 = 0
            withUnsafeMutableBytes(of: &v) { $0.copyMemory(from: UnsafeRawBufferPointer(rebasing: raw[offset..<offset + 4])) }
            return UInt32(littleEndian: v)
        }
        offset += 4
        try need(Int(len))
        let header: Header
        do { header = try JSONDecoder().decode(Header.self, from: data.subdata(in: offset..<offset + Int(len))) } catch {
            throw WorldSave.Invalid(reason: "its header is damaged")
        }
        offset += Int(len)

        let n = header.save.config.population
        let lights = header.lightCount
        guard n >= 16 && n <= 1_048_576 && lights >= 15 && lights <= 2_000_000 else {
            throw WorldSave.Invalid(reason: "its sizes are out of range")
        }
        func take<T>(_ count: Int, _: T.Type) throws -> [T] {
            let bytes = count * MemoryLayout<T>.stride
            try need(bytes)
            let start = offset
            let out = [T](unsafeUninitializedCapacity: count) { buf, initialized in
                data.withUnsafeBytes { raw in
                    UnsafeMutableRawBufferPointer(buf).copyMemory(from: UnsafeRawBufferPointer(rebasing: raw[start..<start + bytes]))
                }
                initialized = count
            }
            offset += bytes
            return out
        }
        var s = header.save
        s.genome = try take(n * Brain.genes, Float.self)
        s.x = try take(n, Float.self)
        s.y = try take(n, Float.self)
        s.d = try take(n, Float.self)
        s.u = try take(n, Float.self)
        s.k = try take(n, Int32.self)
        s.fam = try take(n, Int32.self)
        s.parent = try take(n, UInt32.self)
        s.lx = try take(lights, Float.self)
        s.ly = try take(lights, Float.self)
        try s.validate()
        return s
    }
}
