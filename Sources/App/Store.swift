import Foundation
import UIKit

@MainActor
final class AppStore: ObservableObject {
    @Published var library = LibraryData()
    @Published var settings = SixSettings()
    @Published var settingsTab: Int = 0
    @Published var toastMessage: String?
    @Published var forceVideoSource: Bool = false

    let player = AudioPlayer()

    private let defaults = UserDefaults.standard
    private var listenSecondsBuffer = 0

    var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    var musicDir: URL { dir("music") }
    var videosDir: URL { dir("videos") }
    var coversDir: URL { dir("covers") }
    var assetsDir: URL { dir("assets") }

    private func dir(_ name: String) -> URL {
        let url = documentsURL.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    init() {
        load()
        player.onTrackStarted = { [weak self] track in
            self?.recordPlay(track)
        }
        player.onSecondPlayed = { [weak self] in
            self?.listenSecondsBuffer += 1
            if (self?.listenSecondsBuffer ?? 0) >= 15 {
                self?.flushListenSeconds()
            }
        }
    }

    // MARK: Persistence

    private func load() {
        let libURL = documentsURL.appendingPathComponent("six_library.json")
        if let data = try? Data(contentsOf: libURL),
           let decoded = try? JSONDecoder().decode(LibraryData.self, from: data) {
            library = decoded
        }
        let setURL = documentsURL.appendingPathComponent("six_settings.json")
        if let data = try? Data(contentsOf: setURL),
           let decoded = try? JSONDecoder().decode(SixSettings.self, from: data) {
            settings = decoded
        }
    }

    func saveLibrary() {
        let url = documentsURL.appendingPathComponent("six_library.json")
        if let data = try? JSONEncoder().encode(library) {
            try? data.write(to: url, options: .atomic)
        }
    }

    func saveSettings() {
        let url = documentsURL.appendingPathComponent("six_settings.json")
        if let data = try? JSONEncoder().encode(settings) {
            try? data.write(to: url, options: .atomic)
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
    }

    // MARK: Tracks

    func track(id: String?) -> Track? {
        guard let id else { return nil }
        return library.tracks.first { $0.id == id }
    }

    func url(for track: Track) -> URL {
        musicDir.appendingPathComponent(track.fileName)
    }

    func coverURL(for track: Track) -> URL? {
        guard let name = track.coverFileName else { return nil }
        let u = coversDir.appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    func videoURL(for track: Track) -> URL? {
        guard let name = track.videoFileName else { return nil }
        let u = videosDir.appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    func addTrack(_ track: Track) {
        library.tracks.append(track)
        saveLibrary()
    }

    func updateTrack(_ track: Track) {
        if let i = library.tracks.firstIndex(where: { $0.id == track.id }) {
            library.tracks[i] = track
            saveLibrary()
        }
    }

    func deleteTrack(_ trackID: String) {
        if let track = track(id: trackID) {
            try? FileManager.default.removeItem(at: url(for: track))
            if let cover = coverURL(for: track) { try? FileManager.default.removeItem(at: cover) }
            if let video = videoURL(for: track) { try? FileManager.default.removeItem(at: video) }
            let sidecar = musicDir.appendingPathComponent((track.fileName as NSString).deletingPathExtension + ".lrc")
            try? FileManager.default.removeItem(at: sidecar)
        }
        library.tracks.removeAll { $0.id == trackID }
        library.collections = library.collections.map { c in
            var copy = c
            copy.trackIDs.removeAll { $0 == trackID }
            return copy
        }
        library.playEvents.removeAll { $0.trackID == trackID }
        saveLibrary()
    }

    func isLiked(_ trackID: String) -> Bool {
        library.collections.first { $0.name == "Liked Songs" }?.trackIDs.contains(trackID) ?? false
    }

    func toggleLike(_ trackID: String) {
        var liked = library.collections.first { $0.name == "Liked Songs" }
        if liked == nil {
            liked = MusicCollection(id: "liked-songs", name: "Liked Songs", kind: "playlist")
            library.collections.append(liked!)
        }
        if let idx = library.collections.firstIndex(where: { $0.id == liked!.id }) {
            if library.collections[idx].trackIDs.contains(trackID) {
                library.collections[idx].trackIDs.removeAll { $0 == trackID }
                showToast("Removed from Liked Songs")
            } else {
                library.collections[idx].trackIDs.append(trackID)
                if library.collections[idx].coverFileName == nil {
                    library.collections[idx].coverFileName = track(id: trackID)?.coverFileName
                }
                showToast("Added to Liked Songs")
            }
            saveLibrary()
        }
    }

    private func recordPlay(_ track: Track) {
        let now = Date()
        library.playEvents.append(PlayEvent(ts: now.timeIntervalSince1970, trackID: track.id))
        if let i = library.tracks.firstIndex(where: { $0.id == track.id }) {
            library.tracks[i].playCount += 1
        }
        saveLibrary()
    }

    func flushListenSeconds() {
        guard listenSecondsBuffer > 0 else { return }
        let seconds = listenSecondsBuffer
        listenSecondsBuffer = 0
        let cal = Calendar.current
        let now = Date()
        let weekKey = "listenW\(cal.component(.year, from: now))-\(cal.component(.weekOfYear, from: now))"
        let monthKey = "listenM\(cal.component(.year, from: now))-\(cal.component(.month, from: now))"
        defaults.set(defaults.integer(forKey: "listenTotalSec") + seconds, forKey: "listenTotalSec")
        defaults.set(defaults.integer(forKey: weekKey) + seconds, forKey: weekKey)
        defaults.set(defaults.integer(forKey: monthKey) + seconds, forKey: monthKey)
    }

    func stats() -> ListeningStats {
        let cal = Calendar.current
        let now = Date()
        let weekStart = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)) ?? now
        let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now
        let events = library.playEvents
        let weekKey = "listenW\(cal.component(.year, from: now))-\(cal.component(.weekOfYear, from: now))"
        let monthKey = "listenM\(cal.component(.year, from: now))-\(cal.component(.month, from: now))"
        return ListeningStats(
            allPlays: events.count,
            allMinutes: defaults.integer(forKey: "listenTotalSec") / 60,
            weekPlays: events.filter { $0.ts >= weekStart.timeIntervalSince1970 }.count,
            weekMinutes: defaults.integer(forKey: weekKey) / 60,
            monthPlays: events.filter { $0.ts >= monthStart.timeIntervalSince1970 }.count,
            monthMinutes: defaults.integer(forKey: monthKey) / 60
        )
    }

    func playTrack(_ track: Track, queue: [Track]) {
        player.setSpeed(Float(settings.speed))
        player.applyLoop(settings.loopMode)
        let urls = queue.map { url(for: $0) }
        let start = max(0, queue.firstIndex(where: { $0.id == track.id }) ?? 0)
        player.playQueue(tracks: queue, urls: urls, startIndex: start)
    }

    func playShuffled(_ tracks: [Track]) {
        guard !tracks.isEmpty else { return }
        player.setSpeed(Float(settings.speed))
        player.applyLoop(settings.loopMode)
        let shuffled = tracks.shuffled()
        player.playQueue(tracks: shuffled, urls: shuffled.map { url(for: $0) }, startIndex: 0)
        player.shuffleEnabled = true
    }

    func clearAllData() {
        library = LibraryData()
        settings = SixSettings()
        saveLibrary()
        saveSettings()
        for dirURL in [musicDir, videosDir, coversDir, assetsDir] {
            if let items = try? FileManager.default.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil) {
                for item in items { try? FileManager.default.removeItem(at: item) }
            }
        }
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("listen") {
            defaults.removeObject(forKey: key)
        }
    }
}
