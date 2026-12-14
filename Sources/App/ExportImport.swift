import Foundation

struct BackupManifest: Codable {
    var app: String = "Six"
    var exportedAt: Double = Date().timeIntervalSince1970
    var library: LibraryData
    var settings: SixSettings
    var counters: [String: Int] = [:]
}

enum ExportImport {
    static let appGroupID = "group.com.presssix.sixios"

    // MARK: Export

    @MainActor static func exportBackup(store: AppStore, asSix: Bool) throws -> URL {
        var entries: [(name: String, data: Data)] = []
        var counters: [String: Int] = [:]
        for (key, value) in UserDefaults.standard.dictionaryRepresentation() {
            if key.hasPrefix("listen"), let number = value as? Int {
                counters[key] = number
            }
        }
        let manifest = BackupManifest(library: store.library, settings: store.settings, counters: counters)
        let manifestData = try JSONEncoder().encode(manifest)
        entries.append((name: "manifest.json", data: manifestData))

        func appendFile(_ url: URL, entryName: String) {
            if let data = try? Data(contentsOf: url) {
                entries.append((name: entryName, data: data))
            }
        }
        for track in store.library.tracks {
            appendFile(store.musicDir.appendingPathComponent(track.fileName), entryName: "music/\(track.fileName)")
            if let cover = track.coverFileName {
                appendFile(store.coversDir.appendingPathComponent(cover), entryName: "covers/\(cover)")
            }
            if let video = track.videoFileName {
                appendFile(store.videosDir.appendingPathComponent(video), entryName: "videos/\(video)")
            }
            let lrcName = (track.fileName as NSString).deletingPathExtension + ".lrc"
            appendFile(store.musicDir.appendingPathComponent(lrcName), entryName: "music/\(lrcName)")
        }
        for collection in store.library.collections {
            if let cover = collection.coverFileName {
                appendFile(store.coversDir.appendingPathComponent(cover), entryName: "covers/\(cover)")
            }
        }
        for key in [store.settings.avatarFile, store.settings.bannerFile, store.settings.backgroundFile, store.settings.customFontFile].compactMap({ $0 }) {
            appendFile(store.assetsDir.appendingPathComponent(key), entryName: "assets/\(key)")
        }

        let zipData = makeZip(entries: entries)
        let fileName = asSix ? "six-backup.six" : "six-backup.zip"
        let outURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try zipData.write(to: outURL, options: .atomic)
        return outURL
    }

    // MARK: Import

    @MainActor static func importBackup(from url: URL, store: AppStore) throws -> Int {
        let data: Data
        if url.startAccessingSecurityScopedResource() {
            defer { url.stopAccessingSecurityScopedResource() }
            data = try Data(contentsOf: url)
        } else {
            data = try Data(contentsOf: url)
        }
        let entries = try readZip(data)
        guard let manifestData = entries["manifest.json"],
              let manifest = try? JSONDecoder().decode(BackupManifest.self, from: manifestData),
              manifest.app == "Six" else {
            throw ResolveError.message("That file isn't a Six backup")
        }
        for (name, entryData) in entries {
            let base = (name as NSString).lastPathComponent
            let dest: URL
            if name.hasPrefix("music/") { dest = store.musicDir.appendingPathComponent(base) }
            else if name.hasPrefix("videos/") { dest = store.videosDir.appendingPathComponent(base) }
            else if name.hasPrefix("covers/") { dest = store.coversDir.appendingPathComponent(base) }
            else if name.hasPrefix("assets/") { dest = store.assetsDir.appendingPathComponent(base) }
            else { continue }
            try? entryData.write(to: dest, options: .atomic)
        }
        let validIDs = Set(manifest.library.tracks.map(\.id))
        var library = manifest.library
        library.tracks = library.tracks.filter { FileManager.default.fileExists(atPath: store.musicDir.appendingPathComponent($0.fileName).path) }
        let keptIDs = Set(library.tracks.map(\.id))
        library.collections = library.collections.map { c in
            var copy = c
            copy.trackIDs = copy.trackIDs.filter { keptIDs.contains($0) }
            return copy
        }
        library.playEvents = library.playEvents.filter { keptIDs.contains($0.trackID) }
        _ = validIDs
        store.library = library
        store.settings = manifest.settings
        store.saveLibrary()
        store.saveSettings()
        for (key, value) in manifest.counters {
            UserDefaults.standard.set(value, forKey: key)
        }
        return library.tracks.count
    }

    // MARK: Minimal ZIP writer (stored entries + central directory)

    private static func crc32(_ data: Data) -> UInt32 {
        var table = [UInt32](repeating: 0, count: 256)
        for i in 0..<256 {
            var c = UInt32(i)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1)
            }
            table[i] = c
        }
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFFFFFF
    }

    private static func appendUInt32(_ value: UInt32, to data: inout Data) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }
    private static func appendUInt16(_ value: UInt16, to data: inout Data) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }

    private static func dosDateTime() -> (time: UInt16, date: UInt16) {
        let cal = Calendar.current
        let now = Date()
        let year = max(1980, cal.component(.year, from: now))
        let date = UInt16(((year - 1980) << 9) | (cal.component(.month, from: now) << 5) | cal.component(.day, from: now))
        let time = UInt16((cal.component(.hour, from: now) << 11) | (cal.component(.minute, from: now) << 5) | (cal.component(.second, from: now) / 2))
        return (time, date)
    }

    static func makeZip(entries: [(name: String, data: Data)]) -> Data {
        var out = Data()
        var central = Data()
        let (dosTime, dosDate) = dosDateTime()
        for entry in entries {
            let nameData = Data(entry.name.utf8)
            let crc = crc32(entry.data)
            let size = UInt32(entry.data.count)
            let offset = UInt32(out.count)
            appendUInt32(0x04034B50, to: &out)
            appendUInt16(20, to: &out)
            appendUInt16(0x0800, to: &out)
            appendUInt16(0, to: &out)
            appendUInt16(dosTime, to: &out)
            appendUInt16(dosDate, to: &out)
            appendUInt32(crc, to: &out)
            appendUInt32(size, to: &out)
            appendUInt32(size, to: &out)
            appendUInt16(UInt16(nameData.count), to: &out)
            appendUInt16(0, to: &out)
            out.append(nameData)
            out.append(entry.data)

            appendUInt32(0x02014B50, to: &central)
            appendUInt16(20, to: &central)
            appendUInt16(20, to: &central)
            appendUInt16(0x0800, to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(dosTime, to: &central)
            appendUInt16(dosDate, to: &central)
            appendUInt32(crc, to: &central)
            appendUInt32(size, to: &central)
            appendUInt32(size, to: &central)
            appendUInt16(UInt16(nameData.count), to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(0, to: &central)
            appendUInt32(0, to: &central)
            appendUInt32(offset, to: &central)
            central.append(nameData)
        }
        let centralOffset = UInt32(out.count)
        out.append(central)
        appendUInt32(0x06054B50, to: &out)
        appendUInt16(0, to: &out)
        appendUInt16(0, to: &out)
        appendUInt16(UInt16(entries.count), to: &out)
        appendUInt16(UInt16(entries.count), to: &out)
        appendUInt32(UInt32(central.count), to: &out)
        appendUInt32(centralOffset, to: &out)
        appendUInt16(0, to: &out)
        return out
    }

    static func readZip(_ data: Data) throws -> [String: Data] {
        guard data.count >= 22 else { throw ResolveError.message("That file isn't a zip backup") }
        func u16(_ offset: Int) -> UInt16 {
            data.withUnsafeBytes { raw in
                let base = raw.bindMemory(to: UInt8.self).baseAddress!
                return UInt16(base[offset]) | (UInt16(base[offset + 1]) << 8)
            }
        }
        func u32(_ offset: Int) -> UInt32 {
            data.withUnsafeBytes { raw in
                let base = raw.bindMemory(to: UInt8.self).baseAddress!
                return UInt32(base[offset]) | (UInt32(base[offset + 1]) << 8) | (UInt32(base[offset + 2]) << 16) | (UInt32(base[offset + 3]) << 24)
            }
        }
        // Find End Of Central Directory
        var eocd = -1
        let searchLimit = max(0, data.count - 65557)
        var i = data.count - 22
        while i >= searchLimit {
            if u32(i) == 0x06054B50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw ResolveError.message("That file isn't a zip backup") }
        let totalEntries = Int(u16(eocd + 10))
        var offset = Int(u32(eocd + 16))
        var result: [String: Data] = [:]
        for _ in 0..<totalEntries {
            guard u32(offset) == 0x02014B50 else { break }
            let method = u16(offset + 10)
            let compressedSize = Int(u32(offset + 20))
            let nameLength = Int(u16(offset + 28))
            let extraLength = Int(u16(offset + 30))
            let commentLength = Int(u16(offset + 32))
            let localOffset = Int(u32(offset + 42))
            let nameData = data.subdata(in: (offset + 46)..<(offset + 46 + nameLength))
            let name = String(decoding: nameData, as: UTF8.self)
            if method == 0 {
                let localNameLength = Int(u16(localOffset + 26))
                let localExtraLength = Int(u16(localOffset + 28))
                let dataStart = localOffset + 30 + localNameLength + localExtraLength
                result[name] = data.subdata(in: dataStart..<(dataStart + compressedSize))
            }
            offset += 46 + nameLength + extraLength + commentLength
        }
        return result
    }
}
