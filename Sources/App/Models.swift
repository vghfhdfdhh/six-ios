import Foundation

struct Track: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var artist: String
    var fileName: String
    var coverFileName: String?
    var videoFileName: String?
    var sourceURL: String?
    var duration: Double = 0
    var createdAt: Double = Date().timeIntervalSince1970
    var playCount: Int = 0
}

struct MusicCollection: Codable, Identifiable {
    var id: String
    var name: String
    var kind: String = "playlist" // playlist | album
    var trackIDs: [String] = []
    var coverFileName: String?
}

struct PlayEvent: Codable {
    var ts: Double
    var trackID: String
}

struct LibraryData: Codable {
    var tracks: [Track] = []
    var collections: [MusicCollection] = []
    var playEvents: [PlayEvent] = []
}

struct ListeningStats {
    var allPlays: Int
    var allMinutes: Int
    var weekPlays: Int
    var weekMinutes: Int
    var monthPlays: Int
    var monthMinutes: Int
}

struct SixSettings: Codable {
    var tosAccepted: Bool = false
    var onboarded: Bool = false
    var username: String = ""
    var userIDNumber: String = ""
    var joinedAt: Double = 0
    var avatarFile: String?
    var bannerFile: String?
    var bannerKind: String = "NONE"
    var fontChoice: String = "SYSTEM"
    var customFontFile: String?
    var textScale: Double = 1.0
    var backgroundFile: String?
    var backgroundKind: String = "NONE"
    var backgroundDim: Double = 0.55
    var blurRadius: Double = 24
    var tintOpacity: Double = 0.35
    var accentName: String = "BLUE"
    var navLabels: Bool = false
    var showStats: Bool = true
    var showListeningTo: Bool = true
    var showRecent: Bool = true
    var glassMode: String = "LIQUID"
    var playerMode: String = "COVER_LYRICS"
    var playerStyle: String = "FLAGSHIP"
    var progressStyle: String = "PILL"
    var miniLayout: String = "FLOATING"
    var miniShowArtwork: Bool = true
    var miniShowSkip: Bool = true
    var keepScreenOn: Bool = false
    var lockRotation: Bool = false
    var loopMode: String = "OFF"
    var sortMode: String = "NEWEST"
    var speed: Double = 1.0
    var wifiOnly: Bool = false
    var downloadQuality: String = "SOURCE"
    var devUnlocked: Bool = false
    var devASCII: Bool = false
    var devWireframe: Bool = false
}

struct LrcLine: Identifiable {
    var id: Int { startMs }
    var startMs: Int
    var text: String
}
