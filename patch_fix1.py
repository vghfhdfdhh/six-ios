import pathlib

def patch(path, pairs):
    p = pathlib.Path(path)
    s = p.read_text(encoding="utf-8")
    for old, new in pairs:
        assert old in s, f"{path}: NOT FOUND: {old[:70]}"
        s = s.replace(old, new)
    p.write_text(s, encoding="utf-8")
    print("patched", path)

patch("Sources/App/Components.swift", [
    ("import UIKit\n", """import UIKit

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        let a = Double((hex >> 24) & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, opacity: a == 0 ? 1 : a)
    }
}
"""),
    ("title.trim().first", "title.trimmingCharacters(in: .whitespaces).first"),
    ("func bitrateLabel(for track: Track, store: AppStore) -> String {",
     "@MainActor func bitrateLabel(for track: Track, store: AppStore) -> String {"),
    ("track.fileName.pathExtension", "(track.fileName as NSString).pathExtension"),
])

patch("Sources/App/AudioPlayer.swift", [
    ("MPMediaItemArtwork(bounds: image.size)", "MPMediaItemArtwork(boundsSize: image.size)"),
])

patch("Sources/App/ContentView.swift", [
    ("MiniPlayerView(track: track) { showPlayer = true }",
     "MiniPlayerView(track: track, onOpen: { showPlayer = true })"),
])

patch("Sources/App/PlayerView.swift", [
    ("    private func timeline(_ track: Track) -> some View {",
     "    @ViewBuilder\n    private func timeline(_ track: Track) -> some View {"),
    ("track.fileName.pathExtension", "(track.fileName as NSString).pathExtension"),
])

patch("Sources/App/Store.swift", [
    ("player.setSpeed(settings.speed)", "player.setSpeed(Float(settings.speed))"),
])

patch("Sources/App/TikTok.swift", [
    ("        for ch in \"\\\\/:*?\\\"<>|\" { result = result.replacingOccurrences(of: ch, with: \" \") }",
     "        for ch in [\"\\\\\", \"/\", \":\", \"*\", \"?\", \"\\\"\", \"<\", \">\", \"|\"] { result = result.replacingOccurrences(of: ch, with: \" \") }"),
    ("    static func downloadResolved(", "    @MainActor static func downloadResolved("),
    ("    static func importSharedFile(", "    @MainActor static func importSharedFile("),
    ("    static func redownloadBest(", "    @MainActor static func redownloadBest("),
    ("    static func lyricsSidecarURL(", "    @MainActor static func lyricsSidecarURL("),
    ("    static func readSidecar(", "    @MainActor static func readSidecar("),
])

patch("Sources/App/ExportImport.swift", [
    ("    static func exportBackup(", "    @MainActor static func exportBackup("),
    ("    static func importBackup(", "    @MainActor static func importBackup("),
])

patch("Sources/App/WidgetSync.swift", [
    ("    static func save(store: AppStore) {", "    @MainActor static func save(store: AppStore) {"),
])

patch("Sources/App/DevPanelView.swift", [
    ("""                let formatDesc = t.formatDescriptions.first as? CMFormatDescription
                let sr = formatDesc.map { CMFormatDescriptionGetSampleRate($0) } ?? 0
                let ch = formatDesc.map { CMFormatDescriptionGetChannelCount($0) } ?? 0""",
     """                let desc = t.formatDescriptions.first
                let sr = desc.flatMap { CMFormatDescriptionGetStreamBasicDescription($0)?.pointee.mSampleRate } ?? 0
                let ch = desc.flatMap { CMFormatDescriptionGetStreamBasicDescription($0)?.pointee.mChannelsPerFrame } ?? 0"""),
])

patch("Sources/App/OnboardingView.swift", [
    (".foregroundStyle(usernameValid || username.isEmpty ? .secondary : .red)",
     ".foregroundStyle(usernameValid || username.isEmpty ? Color.secondary : Color.red)"),
])

print("ALL OK")
