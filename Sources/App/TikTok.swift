import Foundation
import AVFoundation
import Network
import UIKit
import UniformTypeIdentifiers

struct ResolvedStream {
    var label: String
    var hint: String
    var url: URL
    var isVideo: Bool
    var ext: String
}

struct ResolvedLink {
    var pageURL: URL
    var title: String
    var author: String
    var musicTitle: String?
    var coverURL: URL?
    var streams: [ResolvedStream]
}

enum ResolveError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let message): return message
        }
    }
}

enum TikTokResolver {
    private static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    static func extractURL(from raw: String) -> URL? {
        guard let regex = try? NSRegularExpression(pattern: "https?://[^\\s\"']+") else { return nil }
        let range = NSRange(raw.startIndex..., in: raw)
        guard let match = regex.firstMatch(in: raw, range: range),
              let r = Range(match.range, in: raw) else { return nil }
        let text = raw[r].trimmingCharacters(in: CharacterSet(charactersIn: ".,)]}"))
        return URL(string: text)
    }

    private static func unescape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "\\u0026", with: "&")
            .replacingOccurrences(of: "\\u003D", with: "=")
            .replacingOccurrences(of: "\\u002F", with: "/")
            .replacingOccurrences(of: "\\\"", with: "\"")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }

    private static func firstGroup(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let r = Range(match.range(at: 1), in: text) else { return nil }
        return unescape(String(text[r]))
    }

    static func resolve(_ rawInput: String) async throws -> ResolvedLink {
        guard let inputURL = extractURL(from: rawInput) else {
            throw ResolveError.message("Paste a TikTok link first — for example https://www.tiktok.com/@user/video/123…")
        }
        guard inputURL.absoluteString.lowercased().contains("tiktok.com") else {
            throw ResolveError.message("That doesn't look like a TikTok link. Six only saves audio from TikTok.")
        }
        var request = URLRequest(url: inputURL)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        let (data, response) = try await URLSession.shared.data(for: request)
        let pageURL = response.url ?? inputURL
        guard let html = String(data: data, encoding: .utf8), !html.isEmpty else {
            throw ResolveError.message("Couldn't open that TikTok link. Check your connection and try again.")
        }

        let musicURLString = firstGroup(pattern: "\"playUrl\"\\s*:\\s*\"(https:[^\"]+)\"", in: html)
        let desc = firstGroup(pattern: "\"desc\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"", in: html)
        let authorID = firstGroup(pattern: "\"uniqueId\"\\s*:\\s*\"([^\"]+)\"", in: html)
        let nickname = firstGroup(pattern: "\"nickname\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"", in: html)
        let musicTitle = firstGroup(pattern: "\"music\"\\s*:\\s*\\{[^}]*?\"title\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"", in: html)
        let coverString = firstGroup(pattern: "\"originCover\"\\s*:\\s*\"([^\"]+)\"", in: html)
            ?? firstGroup(pattern: "\"dynamicCover\"\\s*:\\s*\"([^\"]+)\"", in: html)
            ?? firstGroup(pattern: "\"cover\"\\s*:\\s*\"(https:[^\"]+)\"", in: html)

        var videoURLs: [String] = []
        if let regex = try? NSRegularExpression(pattern: "\"urlList\"\\s*:\\s*\\[([^\\]]+)\\]") {
            let range = NSRange(html.startIndex..., in: html)
            for match in regex.matches(in: html, range: range) {
                guard let r = Range(match.range(at: 1), in: html) else { continue }
                let listText = String(html[r])
                if let inner = try? NSRegularExpression(pattern: "\"(https:[^\"]+)\"") {
                    let innerRange = NSRange(listText.startIndex..., in: listText)
                    for m in inner.matches(in: listText, range: innerRange) {
                        if let rr = Range(m.range(at: 1), in: listText) {
                            let u = unescape(String(listText[rr]))
                            if !videoURLs.contains(u) { videoURLs.append(u) }
                        }
                    }
                }
            }
        }

        var streams: [ResolvedStream] = []
        if let musicURLString, let url = URL(string: musicURLString) {
            streams.append(ResolvedStream(
                label: "Original audio",
                hint: "The song's own audio stream — smallest and best for music",
                url: url,
                isVideo: false,
                ext: extensionOf(musicURLString, fallback: "m4a")
            ))
        }
        for (i, videoURL) in videoURLs.prefix(4).enumerated() {
            guard let url = URL(string: videoURL) else { continue }
            streams.append(ResolvedStream(
                label: i == 0 ? "Video sound · highest quality" : "Video sound · option \(i + 1)",
                hint: "Audio extracted from the video file (larger download)",
                url: url,
                isVideo: true,
                ext: extensionOf(videoURL, fallback: "mp4")
            ))
        }

        guard !streams.isEmpty else {
            throw ResolveError.message("TikTok didn't expose an audio stream for this link. Private, deleted, slideshow or login-walled videos can't be saved this way — try sharing the video itself to Six instead.")
        }

        let cleanTitle = (desc?.split(separator: "\n").first.map(String.init)?.trimmingCharacters(in: .whitespaces))
            ?? musicTitle
            ?? "TikTok audio"
        return ResolvedLink(
            pageURL: pageURL,
            title: cleanTitle.isEmpty ? "TikTok audio" : cleanTitle,
            author: (nickname?.isEmpty == false ? nickname! : (authorID ?? "TikTok")),
            musicTitle: musicTitle,
            coverURL: coverString.flatMap(URL.init(string:)),
            streams: streams
        )
    }

    private static func extensionOf(_ url: String, fallback: String) -> String {
        let path = url.split(separator: "?").first.map(String.init) ?? url
        let ext = (path as NSString).pathExtension.lowercased()
        return ["m4a", "mp3", "mp4", "aac", "ogg", "wav", "webm"].contains(ext) ? ext : fallback
    }
}

enum Downloader {
    static func newID() -> String {
        UUID().uuidString.prefix(8).description
    }

    static func sanitize(_ name: String, fallback: String = "TikTok audio") -> String {
        var result = name
        for ch in ["\\", "/", ":", "*", "?", "\"", "<", ">", "|"] { result = result.replacingOccurrences(of: ch, with: " ") }
        result = result.split(separator: " ").joined(separator: " ").trimmingCharacters(in: .whitespaces)
        if result.isEmpty { return fallback }
        return String(result.prefix(70))
    }

    static func downloadFile(from url: URL, to dest: URL) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let task = URLSession.shared.downloadTask(with: url) { tempURL, _, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let tempURL else {
                    continuation.resume(throwing: ResolveError.message("Download failed."))
                    return
                }
                do {
                    try? FileManager.default.removeItem(at: dest)
                    try FileManager.default.moveItem(at: tempURL, to: dest)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
            task.resume()
        }
    }

    static func duration(of url: URL) async -> Double {
        let asset = AVURLAsset(url: url)
        if let duration = try? await asset.load(.duration) {
            let seconds = duration.seconds
            return seconds.isFinite && seconds > 0 ? seconds : 0
        }
        return 0
    }

    static func extractCover(from source: URL, to dest: URL) -> Bool {
        let asset = AVURLAsset(url: source)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let time = CMTime(seconds: 1.0, preferredTimescale: 600)
        guard let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) else { return false }
        let image = UIImage(cgImage: cgImage)
        guard let data = image.jpegData(compressionQuality: 0.85) else { return false }
        return (try? data.write(to: dest)) != nil
    }

    static func extractAudio(from source: URL, to dest: URL) async throws {
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            throw ResolveError.message("Couldn't read that video's audio.")
        }
        session.outputURL = dest
        session.outputFileType = .m4a
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            session.exportAsynchronously {
                if session.status == .completed {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: session.error ?? ResolveError.message("Audio extraction failed."))
                }
            }
        }
        guard FileManager.default.fileExists(atPath: dest.path) else {
            throw ResolveError.message("Audio extraction produced an empty file.")
        }
    }

    @MainActor static func downloadResolved(_ resolved: ResolvedLink, stream: ResolvedStream, store: AppStore) async throws -> Track {
        let id = newID()
        let title = sanitize(resolved.musicTitle ?? resolved.title)
        let artist = sanitize(resolved.author, fallback: "TikTok")
        var videoName: String?
        let audioURL: URL
        if stream.isVideo {
            let sourceURL = store.videosDir.appendingPathComponent("\(id)_source.\(stream.ext)")
            try await downloadFile(from: stream.url, to: sourceURL)
            videoName = sourceURL.lastPathComponent
            audioURL = store.musicDir.appendingPathComponent("\(id).m4a")
            try await extractAudio(from: sourceURL, to: audioURL)
        } else {
            audioURL = store.musicDir.appendingPathComponent("\(id).\(stream.ext)")
            try await downloadFile(from: stream.url, to: audioURL)
        }
        var coverName: String?
        if let coverURL = resolved.coverURL {
            let coverDest = store.coversDir.appendingPathComponent("\(id).jpg")
            if (try? await downloadFile(from: coverURL, to: coverDest)) != nil {
                coverName = coverDest.lastPathComponent
            }
        }
        if coverName == nil, let videoName {
            let coverDest = store.coversDir.appendingPathComponent("\(id).jpg")
            if extractCover(from: store.videosDir.appendingPathComponent(videoName), to: coverDest) {
                coverName = coverDest.lastPathComponent
            }
        }
        return Track(
            id: id,
            title: title,
            artist: artist,
            fileName: audioURL.lastPathComponent,
            coverFileName: coverName,
            videoFileName: videoName,
            sourceURL: resolved.pageURL.absoluteString,
            duration: await duration(of: audioURL),
            createdAt: Date().timeIntervalSince1970
        )
    }

    @MainActor static func importSharedFile(at sourceURL: URL, store: AppStore) async throws -> Track {
        let id = newID()
        let ext = sourceURL.pathExtension.lowercased()
        let displayName = sourceURL.lastPathComponent
        let title = sanitize((displayName as NSString).deletingPathExtension, fallback: "TikTok video")
        let isVideo = ["mp4", "mov", "m4v"].contains(ext)
        if isVideo {
            let videoDest = store.videosDir.appendingPathComponent("\(id).\(ext.isEmpty ? "mp4" : ext)")
            try FileManager.default.copyItem(at: sourceURL, to: videoDest)
            let coverDest = store.coversDir.appendingPathComponent("\(id).jpg")
            let coverName = extractCover(from: videoDest, to: coverDest) ? coverDest.lastPathComponent : nil
            let audioDest = store.musicDir.appendingPathComponent("\(id).m4a")
            try await extractAudio(from: videoDest, to: audioDest)
            return Track(
                id: id, title: title, artist: "TikTok",
                fileName: audioDest.lastPathComponent,
                coverFileName: coverName,
                videoFileName: videoDest.lastPathComponent,
                sourceURL: sourceURL.absoluteString,
                duration: await duration(of: audioDest),
                createdAt: Date().timeIntervalSince1970
            )
        } else {
            let dest = store.musicDir.appendingPathComponent("\(id).\(ext.isEmpty ? "m4a" : ext)")
            try FileManager.default.copyItem(at: sourceURL, to: dest)
            return Track(
                id: id, title: title, artist: "TikTok",
                fileName: dest.lastPathComponent,
                sourceURL: sourceURL.absoluteString,
                duration: await duration(of: dest),
                createdAt: Date().timeIntervalSince1970
            )
        }
    }

    @MainActor static func redownloadBest(_ track: Track, store: AppStore) async throws -> Track {
        guard let source = track.sourceURL else {
            throw ResolveError.message("This song has no source link to re-download from.")
        }
        let resolved = try await TikTokResolver.resolve(source)
        guard let stream = resolved.streams.first(where: { $0.isVideo }) ?? resolved.streams.first else {
            throw ResolveError.message("No downloadable stream found for that link anymore.")
        }
        let fresh = try await downloadResolved(resolved, stream: stream, store: store)
        var updated = track
        updated.fileName = fresh.fileName
        updated.coverFileName = fresh.coverFileName ?? track.coverFileName
        updated.videoFileName = fresh.videoFileName ?? track.videoFileName
        if fresh.duration > 0 { updated.duration = fresh.duration }
        return updated
    }

    static func isOnWifi() -> Bool {
        // Best-effort check without extra frameworks: assume Wi-Fi if the device reports anything reachable.
        // NWPathMonitor synchronous snapshot:
        let monitor = NWPathMonitor()
        let semaphore = DispatchSemaphore(value: 0)
        var isWifi = true
        monitor.pathUpdateHandler = { path in
            if path.status == .satisfied {
                isWifi = path.usesInterfaceType(.wifi)
            }
            semaphore.signal()
        }
        monitor.start(queue: DispatchQueue(label: "six.wifi.check"))
        _ = semaphore.wait(timeout: .now() + 0.5)
        monitor.cancel()
        return isWifi
    }

    @MainActor static func lyricsSidecarURL(for track: Track, store: AppStore) -> URL {
        let base = (track.fileName as NSString).deletingPathExtension
        return store.musicDir.appendingPathComponent("\(base).lrc")
    }

    @MainActor static func readSidecar(for track: Track, store: AppStore) -> String? {
        try? String(contentsOf: lyricsSidecarURL(for: track, store: store), encoding: .utf8)
    }

    static func fetchAndCacheLyrics(title: String, artist: String, sidecar: URL) async -> String? {
        if let existing = try? String(contentsOf: sidecar, encoding: .utf8), !existing.isEmpty {
            return existing
        }
        let cleanTitle = title.split(separator: "(").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? title
        guard var components = URLComponents(string: "https://lrclib.net/api/get") else { return nil }
        components.queryItems = [
            URLQueryItem(name: "track_name", value: cleanTitle),
            URLQueryItem(name: "artist_name", value: artist),
        ]
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Six/1.0 (iOS) presssix", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let synced = json["syncedLyrics"] as? String, !synced.isEmpty else { return nil }
        try? synced.write(to: sidecar, atomically: true, encoding: .utf8)
        return synced
    }

    static func parseLRC(_ content: String) -> [LrcLine] {
        var lines: [LrcLine] = []
        guard let regex = try? NSRegularExpression(pattern: "\\[(\\d{1,3}):(\\d{2})(?:[.:](\\d{1,3}))?\\]") else { return [] }
        for raw in content.components(separatedBy: .newlines) {
            let range = NSRange(raw.startIndex..., in: raw)
            let matches = regex.matches(in: raw, range: range)
            guard let last = matches.last, let textRange = Range(last.range, in: raw) else { continue }
            let text = String(raw[textRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            if text.isEmpty { continue }
            for match in matches {
                guard let mRange = Range(match.range(at: 1), in: raw),
                      let sRange = Range(match.range(at: 2), in: raw) else { continue }
                let minutes = Int(raw[mRange]) ?? 0
                let seconds = Int(raw[sRange]) ?? 0
                var frac = 0
                if match.numberOfRanges > 3, let fRange = Range(match.range(at: 3), in: raw) {
                    let f = String(raw[fRange])
                    frac = f.count == 1 ? (Int(f) ?? 0) * 100 : (f.count == 2 ? (Int(f) ?? 0) * 10 : Int(f) ?? 0)
                }
                lines.append(LrcLine(startMs: minutes * 60000 + seconds * 1000 + frac, text: text))
            }
        }
        return lines.sorted { $0.startMs < $1.startMs }
    }
}
