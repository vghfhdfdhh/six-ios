import WidgetKit
import SwiftUI
import UIKit

struct SixEntry: TimelineEntry {
    var date: Date
    var title: String
    var artist: String
    var isPlaying: Bool
    var hasTrack: Bool
    var coverImage: UIImage?
}

struct SixProvider: TimelineProvider {
    static let groupID = "group.com.presssix.sixios"

    func placeholder(in context: Context) -> SixEntry {
        SixEntry(date: Date(), title: "Nothing playing", artist: "Open Six", isPlaying: false, hasTrack: false, coverImage: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (SixEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SixEntry>) -> Void) {
        let entry = currentEntry()
        let next = Timeline<SixEntry>(entries: [entry], policy: .atEnd)
        completion(next)
    }

    private func currentEntry() -> SixEntry {
        let suite = UserDefaults(suiteName: Self.groupID)
        let title = suite?.string(forKey: "widgetTitle") ?? "Nothing playing"
        let artist = suite?.string(forKey: "widgetArtist") ?? "Open Six"
        let playing = suite?.bool(forKey: "widgetIsPlaying") ?? false
        let hasTrack = suite?.bool(forKey: "widgetTrackID") != nil
        var cover: UIImage?
        if let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.groupID) {
            cover = UIImage(contentsOfFile: container.appendingPathComponent("widget-cover.jpg").path)
        }
        return SixEntry(date: Date(), title: title, artist: artist, isPlaying: playing, hasTrack: hasTrack, coverImage: cover)
    }
}

struct SixWidgetView: View {
    var entry: SixEntry

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let cover = entry.coverImage {
                    Image(uiImage: cover).resizable().scaledToFill()
                } else {
                    ZStack {
                        Color.black
                        Image("SixLogo").resizable().scaledToFit().padding(8)
                    }
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(entry.artist)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Link(destination: URL(string: "sixios://prev")!) {
                Image(systemName: "backward.fill").foregroundStyle(.white)
            }
            Link(destination: URL(string: "sixios://toggle")!) {
                Image(systemName: entry.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
            }
            Link(destination: URL(string: "sixios://next")!) {
                Image(systemName: "forward.fill").foregroundStyle(.white)
            }
        }
        .padding(12)
        .widgetURL(URL(string: "sixios://open"))
    }
}

@main
struct SixWidgetBundle: WidgetBundle {
    var body: some Widget {
        SixWidget()
    }
}

struct SixWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SixWidget", provider: SixProvider()) { entry in
            SixWidgetView(entry: entry)
                .containerBackground(Color(red: 0.08, green: 0.08, blue: 0.09), for: .widget)
        }
        .configurationDisplayName("Six Player")
        .description("Now playing in Six")
        .supportedFamilies([.systemMedium])
    }
}
