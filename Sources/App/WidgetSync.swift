import Foundation
import UIKit
import WidgetKit

/// Mirrors the current track into the app-group defaults the widget reads.
enum WidgetSync {
    static let groupID = "group.com.presssix.sixios"

    @MainActor static func save(store: AppStore) {
        guard let suite = UserDefaults(suiteName: groupID) else { return }
        let track = store.player.currentTrack
        suite.set(track?.title, forKey: "widgetTitle")
        suite.set(track?.artist, forKey: "widgetArtist")
        suite.set(store.player.isPlaying, forKey: "widgetIsPlaying")
        suite.set(track?.id, forKey: "widgetTrackID")
        if let track, let coverURL = store.coverURL(for: track),
           let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID),
           let image = UIImage(contentsOfFile: coverURL.path),
           let data = image.jpegData(compressionQuality: 0.8) {
            try? data.write(to: container.appendingPathComponent("widget-cover.jpg"), options: .atomic)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
