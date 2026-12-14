import UIKit

/// Renders the shareable stats photo: logo squircle at the top over a #313131 → #141414 gradient.
enum StatsPhoto {
    static func generate(store: AppStore) -> URL {
        let width: CGFloat = 1080
        let height: CGFloat = 1440
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
        let image = renderer.image { context in
            let rect = CGRect(x: 0, y: 0, width: width, height: height)
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [UIColor(red: 0x31 / 255.0, green: 0x31 / 255.0, blue: 0x31 / 255.0, alpha: 1).cgColor,
                         UIColor(red: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x14 / 255.0, alpha: 1).cgColor] as CFArray,
                locations: [0, 1]
            )!
            context.cgContext.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: height), options: [])

            // Squircle logo
            let logoSize: CGFloat = 380
            let logoRect = CGRect(x: (width - logoSize) / 2, y: 110, width: logoSize, height: logoSize)
            let clipPath = UIBezierPath(roundedRect: logoRect, cornerRadius: 104)
            context.cgContext.saveGState()
            clipPath.addClip()
            UIColor.black.setFill()
            context.cgContext.fill(logoRect)
            if let logo = UIImage(named: "SixLogo") {
                let scale = max(logoSize / logo.size.width, logoSize / logo.size.height)
                let drawSize = CGSize(width: logo.size.width * scale, height: logo.size.height * scale)
                logo.draw(in: CGRect(x: logoRect.minX + (logoSize - drawSize.width) / 2,
                                     y: logoRect.minY + (logoSize - drawSize.height) / 2,
                                     width: drawSize.width, height: drawSize.height))
            }
            context.cgContext.restoreGState()
            UIColor.white.withAlphaComponent(0.27).setStroke()
            clipPath.lineWidth = 3
            clipPath.stroke()

            func drawText(_ text: String, y: CGFloat, size: CGFloat, weight: UIFont.Weight, color: UIColor, spacing: CGFloat = 0) -> CGFloat {
                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = .center
                if spacing != 0 {
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: size, weight: weight),
                        .foregroundColor: color,
                        .paragraphStyle: paragraph,
                        .kern: spacing,
                    ]
                    NSString(string: text).draw(in: CGRect(x: 0, y: y, width: width, height: size * 1.6), withAttributes: attrs)
                } else {
                    NSString(string: text).draw(in: CGRect(x: 0, y: y, width: width, height: size * 1.6), withAttributes: [
                        .font: UIFont.systemFont(ofSize: size, weight: weight),
                        .foregroundColor: color,
                        .paragraphStyle: paragraph,
                    ])
                }
                return y + size * 1.6
            }

            var y = logoRect.maxY + 30
            let gray = UIColor(red: 0xAA / 255.0, green: 0xAA / 255.0, blue: 0xB3 / 255.0, alpha: 1)
            y = drawText("S I X", y: y, size: 34, weight: .regular, color: gray, spacing: 10)
            y += 6
            let username = store.settings.username.isEmpty ? "six user" : store.settings.username
            y = drawText(username, y: y, size: username.count > 14 ? 58 : 76, weight: .bold, color: .white)
            centerTextHelper(&y)
            y = drawText("USR#\(store.settings.userIDNumber)", y: y, size: 32, weight: .regular, color: UIColor(red: 0x99 / 255.0, green: 0x99 / 255.0, blue: 0xA3 / 255.0, alpha: 1))
            y += 56
            y = drawText("TOTAL LISTENS", y: y, size: 36, weight: .regular, color: gray, spacing: 8)
            y = drawText("\(store.stats().allPlays)", y: y, size: 170, weight: .bold, color: .white)
            y = drawText("\(store.stats().allMinutes / 60) hours listened · \(store.stats().monthPlays) songs this month", y: y, size: 42, weight: .regular, color: UIColor(red: 0xCC / 255.0, green: 0xCC / 255.0, blue: 0xD4 / 255.0, alpha: 1))

            if let topID = store.library.playEvents.reduce(into: [String: Int]()) { counts, event in
                counts[event.trackID, default: 0] += 1
            }.max(by: { $0.value < $1.value })?.key,
               let topTrack = store.track(id: topID) {
                y += 30
                y = drawText("TOP SONG", y: y, size: 32, weight: .regular, color: gray, spacing: 8)
                y = drawText(String(topTrack.title.prefix(34)), y: y, size: 48, weight: .bold, color: .white)
                _ = drawText(String(topTrack.artist.prefix(40)), y: y, size: 36, weight: .regular, color: gray)
            }
            _ = rect
        }
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("six-stats-\(Int(Date().timeIntervalSince1970)).png")
        if let data = image.pngData() {
            try? data.write(to: fileURL, options: .atomic)
        }
        return fileURL
    }

    private static func centerTextHelper(_ y: inout CGFloat) {
        y += 4
    }
}
