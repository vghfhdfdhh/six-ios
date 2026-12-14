import SwiftUI
import UIKit

extension Color {
    init(_ hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        let a = Double((hex >> 24) & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, opacity: a == 0 ? 1 : a)
    }
}

struct CoverView: View {
    var track: Track?
    var coverFileName: String?
    var title: String = "Six"
    var size: CGFloat
    var corner: CGFloat = 14

    @EnvironmentObject var store: AppStore

    var body: some View {
        let imageURL: URL? = {
            if let track, let url = store.coverURL(for: track) { return url }
            if let coverFileName {
                let u = store.coversDir.appendingPathComponent(coverFileName)
                return FileManager.default.fileExists(atPath: u.path) ? u : nil
            }
            return nil
        }()
        ZStack {
            LinearGradient(
                colors: [Color(hue: hue, saturation: 0.55, brightness: 0.5), Color(hue: hue + 0.08, saturation: 0.65, brightness: 0.3)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let imageURL, let uiImage = UIImage(contentsOfFile: imageURL.path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(String(title.trimmingCharacters(in: .whitespaces).first?.uppercased() ?? "S"))
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner))
    }

    private var hue: Double {
        let seed = abs((track?.id ?? title).hashValue % 360)
        return Double(seed) / 360.0
    }
}

struct SectionHeader: View {
    var title: String
    var body: some View {
        Text(title)
            .font(.system(size: 26, weight: .bold))
            .foregroundStyle(.white)
    }
}

struct EmptyStateView: View {
    var title: String
    var bodyText: String
    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(bodyText)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
    }
}

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "0:00" }
    let total = Int(seconds)
    let h = total / 3600
    let m = (total % 3600) / 60
    let s = total % 60
    if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
    return String(format: "%d:%02d", m, s)
}

@MainActor func bitrateLabel(for track: Track, store: AppStore) -> String {
    let url = store.url(for: track)
    if track.duration > 0, let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber, size.intValue > 0 {
        let kbps = size.intValue * 8 / Int(track.duration * 1000)
        if kbps > 0 { return "\(kbps) kbps" }
    }
    return (track.fileName as NSString).pathExtension.uppercased()
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct ShareItem: Identifiable {
    var id = UUID()
    var url: URL
}

struct PhotoPickerItemCopy {
    static func saveImageData(_ data: Data, to directory: URL, prefix: String) -> String? {
        let name = "\(prefix)-\(UUID().uuidString.prefix(8)).jpg"
        let dest = directory.appendingPathComponent(name)
        guard (try? data.write(to: dest)) != nil else { return nil }
        return name
    }
}
