import SwiftUI
import AVFoundation
import CoreMedia

struct DevPanelView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer
    @StateObject private var dev = DevState.shared

    @State private var metaLines: [String] = []
    @State private var roomLevel: String = "off"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            studioConsole
            xrayHUD
            secretToys
        }
    }

    // MARK: Studio Console

    private var studioConsole: some View {
        DevCard(title: "Studio Console") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    NodeChip(label: "Source", on: true) {}
                    arrow
                    NodeChip(label: "EQ", on: devEQ) { devEQ.toggle() }
                    arrow
                    NodeChip(label: "Reverb", on: devReverb) { devReverb.toggle() }
                    arrow
                    NodeChip(label: "Limiter", on: devLimiter) { devLimiter.toggle() }
                    arrow
                    NodeChip(label: "Output", on: true) {}
                }
                .padding(.vertical, 6)
            }
            Text("Patchbay toggles are stored for the session. Speed-based effects below apply live.")
                .font(.caption).foregroundStyle(.secondary)

            GroupLabel("Bit crusher")
            chipRow([(16, "Off · 16-bit"), (12, "12-bit"), (8, "8-bit"), (4, "4-bit"), (1, "1-bit")]) { bits in
                dev.bitBits = bits
            } selected: { dev.bitBits }

            GroupLabel("Bluetooth codec (simulated)")
            codecRow([("SBC", 1), ("AAC", 2), ("aptX", 3), ("LDAC", 4)]) { name, hold in
                dev.codec = name
                dev.holdFactor = hold
            } selectedName: { dev.codec }

            GroupLabel("Mid / Side solo")
            HStack(spacing: 8) {
                DevChipButton(label: "Normal", selected: dev.msMode == 0) { dev.msMode = 0 }
                DevChipButton(label: "Mid", selected: dev.msMode == 1) { dev.msMode = 1 }
                DevChipButton(label: "Side", selected: dev.msMode == 2) { dev.msMode = 2 }
            }

            GroupLabel("Virtual head position")
            GeometryReader { geo in
                ZStack {
                    RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.05))
                    Rectangle().fill(Color.white.opacity(0.15)).frame(height: 1)
                    Text("L").font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 12)
                    Text("R").font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 12)
                    Circle().fill(Color.white).frame(width: 26, height: 26)
                        .offset(x: CGFloat(dev.pan) * (geo.size.width / 2 - 20))
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { value in
                        let x = Float((value.location.x / max(geo.size.width, 1)) * 2 - 1)
                        dev.pan = min(max(x, -1), 1)
                    }
                )
            }
            .frame(height: 110)

            ToggleRow(title: "Phase inversion ghost", subtitle: "Micro-delayed inverted copy", isOn: $dev.phaseInvert)
            ToggleRow(title: "Sub-harmonic", subtitle: "Low thump under the track", isOn: $dev.subMix)
            ToggleRow(title: "Granular freeze", subtitle: "Holds repeating 50ms grains", isOn: $dev.grainFreeze)
            ToggleRow(title: "Tape deterioration", subtitle: "Worse the more you play this song", isOn: $dev.tapeDeterioration) { v in
                if !v { player.setSpeed(Float(store.settings.speed)) }
            }
            ToggleRow(title: "Chaos / gremlin mode", subtitle: "Speed stutters and clock jitter", isOn: $dev.chaos) { v in
                if !v { player.setSpeed(Float(store.settings.speed)) }
            }
            ToggleRow(title: "Shepard pitch illusion", subtitle: "Feels like it rises forever", isOn: $dev.shepard) { v in
                if !v { player.setSpeed(Float(store.settings.speed)) }
            }
            ToggleRow(title: "Room-noise adaptive", subtitle: "Mic measures the room, volume compensates", isOn: $dev.roomNoise) { v in
                roomLevel = v ? "listening…" : "off"
            }
            if dev.roomNoise {
                Text("Room level: \(roomLevel)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
    }

    // Patchbay local toggles (session only)
    @State private var devEQ = false
    @State private var devReverb = false
    @State private var devLimiter = false

    private var arrow: some View {
        Text("→").foregroundStyle(.secondary)
    }

    // MARK: X-Ray HUD

    private var xrayHUD: some View {
        DevCard(title: "X-Ray HUD") {
            GroupLabel("Playback buffers")
            VStack(alignment: .leading, spacing: 4) {
                mono("Position \(formatTime(player.position)) / \(formatTime(player.duration))")
                mono("Buffered ahead \(formatTime(player.bufferedAhead)) · speed \(String(format: "%.2f", player.speed))x")
                mono("Queue \(player.queueIndex + 1)/\(player.queue.count) · \(player.isPlaying ? "playing" : "paused")")
                mono("Loop \(player.loopMode) · Sleep \(player.sleepRemainingSec)s")
            }
            .padding(.vertical, 6)

            GroupLabel("File forensics")
            Button {
                Task { metaLines = await analyzeCurrent() }
            } label: {
                Text(metaLines.isEmpty ? "Analyze current song" : "Analyze again")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .tint(.white)
            ForEach(metaLines, id: \.self) { line in
                Text(line)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, metaLines.isEmpty ? 0 : 6)
        }
    }

    private var secretToys: some View {
        DevCard(title: "Secret Toys") {
            ToggleRow(title: "ASCII terminal mode", subtitle: "Green-on-black ASCII player visuals", isOn: Binding(
                get: { store.settings.devASCII },
                set: { store.settings.devASCII = $0; store.saveSettings() }
            ))
            ToggleRow(title: "Wireframe X-Ray", subtitle: "Glowing UI boxes + FPS over everything", isOn: Binding(
                get: { store.settings.devWireframe },
                set: { store.settings.devWireframe = $0; store.saveSettings() }
            ))
            Text("Meters sleep when the music stops — everything here listens to the live player.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)
        }
    }

    private func analyzeCurrent() async -> [String] {
        guard let track = player.currentTrack else { return ["Nothing is playing right now."] }
        let url = store.url(for: track)
        var lines: [String] = []
        if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let size = attrs[.size] as? NSNumber {
            lines.append("file: \(track.fileName) · \(size.intValue / 1024) KB")
        }
        let asset = AVURLAsset(url: url)
        if let format = try? await asset.load(.duration) {
            lines.append("duration: \(formatTime(format.seconds))")
        }
        if let tracks = try? await asset.loadTracks(withMediaType: .audio) {
            for (i, t) in tracks.enumerated() {
                let desc = t.formatDescriptions.first
                let sr = desc.flatMap { CMFormatDescriptionGetStreamBasicDescription($0)?.pointee.mSampleRate } ?? 0
                let ch = desc.flatMap { CMFormatDescriptionGetStreamBasicDescription($0)?.pointee.mChannelsPerFrame } ?? 0
                lines.append("track\(i): audio · \(Int(sr))Hz · \(ch)ch")
            }
        }
        if let metadata = try? await asset.load(.metadata) {
            for item in metadata {
                if let key = item.commonKey?.rawValue, let value = item.stringValue {
                    lines.append("\(key): \(value)")
                }
            }
        }
        lines.append("plays: \(track.playCount)")
        return lines
    }

    private func mono(_ text: String) -> some View {
        Text(text)
            .font(.callout.monospaced())
            .foregroundStyle(.secondary)
    }

    private func GroupLabel(_ text: String) -> some View {
        Text(text)
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.top, 10)
    }

    private func chipRow(_ options: [(Int, String)], onSelect: @escaping (Int) -> Void, selected: @escaping () -> Int) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.0) { value, label in
                    DevChipButton(label: label, selected: selected() == value) { onSelect(value) }
                }
            }
            .padding(.vertical, 6)
        }
    }

    private func codecRow(_ options: [(String, Int)], onSelect: @escaping (String, Int) -> Void, selectedName: @escaping () -> String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.0) { name, hold in
                    DevChipButton(label: name, selected: selectedName() == name) { onSelect(name, hold) }
                }
            }
            .padding(.vertical, 6)
        }
    }
}

private struct DevCard<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .padding(.bottom, 6)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 26).fill(Color(0xFF141416)))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }
}

private struct ToggleRow: View {
    var title: String
    var subtitle: String?
    @Binding var isOn: Bool
    var onChange: ((Bool) -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(.white)
                if let subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(.white)
                .onChange(of: isOn) { _, newValue in onChange?(newValue) }
        }
        .padding(.vertical, 8)
    }
}

private struct DevChipButton: View {
    var label: String
    var selected: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption.weight(.bold))
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Capsule().fill(selected ? Color.white : Color.white.opacity(0.10)))
                .foregroundStyle(selected ? .black : .white)
        }
        .buttonStyle(.plain)
    }
}

private struct NodeChip: View {
    var label: String
    var on: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(on ? Color.white : Color.white.opacity(0.10))
                    Text(String(label.prefix(2)))
                        .font(.headline.weight(.black))
                        .foregroundStyle(on ? .black : .white)
                }
                .frame(width: 58, height: 58)
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(on ? .white : .secondary)
            }
        }
        .buttonStyle(.plain)
    }
}
