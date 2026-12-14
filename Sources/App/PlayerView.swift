import SwiftUI
import AVKit

struct PlayerView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer

    var previewStyle: String? = nil
    var preview: Bool = false
    var onClose: (() -> Void)? = nil
    var onShowUpNext: (() -> Void)? = nil
    var onEditSettings: (() -> Void)? = nil

    @State private var lyricsExpanded = false
    @State private var lyrics: [LrcLine] = []
    @State private var showStyles = false

    private var style: String { previewStyle ?? store.settings.playerStyle }
    private var track: Track? { player.currentTrack }
    private var duration: Double { player.duration > 0 ? player.duration : (track?.duration ?? 0) }
    private var fraction: Double { duration > 0 ? min(max(player.position / duration, 0), 1) : 0 }
    private var useVideo: Bool {
        store.forceVideoSource || store.settings.playerMode == "VIDEO_FIRST"
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if preview {
                let sample = Track(
                    id: "sample", title: "Song title", artist: "Artist",
                    fileName: "", coverFileName: nil, videoFileName: nil, sourceURL: nil,
                    duration: 187, createdAt: 0, playCount: 0
                )
                styleBody(track: track ?? sample)
                    .disabled(true)
            } else if let track {
                styleBody(track: track)
            } else {
                VStack(spacing: 12) {
                    Text("Nothing playing").font(.title3.weight(.bold)).foregroundStyle(.white)
                    Text("Save a song from Home or Library.").foregroundStyle(.secondary)
                }
            }
            if store.settings.devASCII && !preview {
                AsciiOverlayView(position: player.position, isPlaying: player.isPlaying)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            dragHandle
        }
        .task(id: track?.id) {
            await loadLyrics()
        }
        .sheet(isPresented: $showStyles) {
            StylesView(onEdit: {
                showStyles = false
                onEditSettings?()
            })
            .environmentObject(store)
            .environmentObject(player)
        }
        .onAppear {
            if store.settings.playerMode == "COVER_LYRICS" && style == "FLAGSHIP" {
                // tap cover to expand; start collapsed
            }
        }
    }

    private var dragHandle: some View {
        VStack {
            Capsule()
                .fill(Color.white.opacity(0.55))
                .frame(width: 56, height: 5)
                .padding(.top, 8)
                .gesture(
                    DragGesture().onEnded { value in
                        if value.translation.height > 110 { onClose?() }
                    }
                )
            Spacer()
        }
    }

    @ViewBuilder
    private func styleBody(track: Track) -> some View {
        switch style {
        case "TURNTABLE": turntable(track)
        case "IPOD": ipod(track)
        case "POSTER": poster(track)
        case "TIMELINE": timeline(track)
        case "CASSETTE": cassette(track)
        case "ORBIT": orbit(track)
        case "DUO": duo(track)
        default: flagship(track)
        }
    }

    // MARK: Shared bits

    private func transportRow(iconSize: CGFloat = 52) -> some View {
        HStack {
            Spacer()
            Button { player.previous() } label: {
                Image(systemName: "backward.fill").font(.system(size: iconSize * 0.8)).foregroundStyle(.white)
            }
            .disabled(preview)
            Spacer()
            Button { player.toggle() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.system(size: iconSize))
                    .foregroundStyle(.white)
            }
            .disabled(preview)
            Spacer()
            Button { player.next() } label: {
                Image(systemName: "forward.fill").font(.system(size: iconSize * 0.8)).foregroundStyle(.white)
            }
            .disabled(preview)
            Spacer()
        }
    }

    private func timesRow(dark: Bool = false) -> some View {
        HStack {
            Text(formatTime(player.position))
            Spacer()
            Text(formatTime(duration))
        }
        .font(.callout)
        .foregroundStyle(dark ? Color.black.opacity(0.65) : Color.white.opacity(0.65))
    }

    private func progressView(dark: Bool = false) -> some View {
        Group {
            switch store.settings.progressStyle {
            case "WAVEFORM":
                WaveformSeekView(fraction: fraction, seedKey: track?.id ?? "six", isPlaying: player.isPlaying) { f in
                    if !preview { player.seekFraction(f) }
                }
                .frame(height: 52)
            case "THIN":
                Slider(value: Binding(get: { fraction }, set: { if !preview { player.seekFraction($0) } }), in: 0...1)
                    .tint(dark ? .black : .white)
            default:
                Slider(value: Binding(get: { fraction }, set: { if !preview { player.seekFraction($0) } }), in: 0...1)
                    .tint(dark ? .black : .white)
                    .controlSize(.large)
            }
        }
    }

    private func pillsRow(dark: Bool = false) -> some View {
        HStack(spacing: 10) {
            Button {
                let mode = player.cycleLoop()
                store.settings.loopMode = mode
                store.saveSettings()
                store.showToast(mode == "ALL" ? "Loop playlist" : (mode == "ONE" ? "Loop this song" : "Loop off"))
            } label: {
                Label(loopLabel, systemImage: player.loopMode == "ONE" ? "repeat.1" : "repeat")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.bordered)
            .disabled(preview)

            Button {
                let s = player.cycleSpeed()
                store.showToast("Speed \(speedLabel(s))")
            } label: {
                Text(speedLabel(player.speed)).font(.caption.weight(.bold))
            }
            .buttonStyle(.bordered)
            .disabled(preview)

            Button {
                let options = [0, 10, 20, 30, 60]
                let current = (player.sleepRemainingSec + 59) / 60
                let next = options[((options.firstIndex(of: current) ?? 0) + 1) % options.count]
                player.setSleepTimer(minutes: next)
                store.showToast(next == 0 ? "Sleep timer off" : "Sleep timer · \(next) min")
            } label: {
                Text(player.sleepRemainingSec > 0 ? "\((player.sleepRemainingSec + 59) / 60) min" : "Timer")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.bordered)
            .disabled(preview)
        }
        .tint(dark ? .black : .white)
    }

    private var loopLabel: String {
        switch player.loopMode {
        case "ALL": return "Loop"
        case "ONE": return "Loop 1"
        default: return "Loop off"
        }
    }

    private func speedLabel(_ s: Float) -> String {
        if s == 1 { return "1x" }
        var text = String(format: "%.2fx", s)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    private func coverGestures(track: Track) -> some Gesture {
        let drag = DragGesture(minimumDistance: 24)
            .onEnded { value in
                guard !preview else { return }
                if value.translation.height > 110 {
                    onClose?()
                } else if value.translation.width < -80 {
                    player.next()
                } else if value.translation.width > 80 {
                    player.previous()
                }
            }
        let doubleTap = TapGesture(count: 2).onEnded {
            guard !preview else { return }
            store.toggleLike(track.id)
        }
        return drag.simultaneously(with: doubleTap)
    }

    private func loadLyrics() async {
        guard let track else { lyrics = []; return }
        if let text = Downloader.readSidecar(for: track, store: store) {
            lyrics = Downloader.parseLRC(text)
            return
        }
        if let text = await Downloader.fetchAndCacheLyrics(
            title: track.title,
            artist: track.artist,
            sidecar: Downloader.lyricsSidecarURL(for: track, store: store)
        ) {
            lyrics = Downloader.parseLRC(text)
        }
    }

    private var currentLineIndex: Int {
        let ms = Int(player.position * 1000)
        var idx = -1
        for (i, line) in lyrics.enumerated() where ms >= line.startMs { idx = i }
        return idx
    }

    private var currentLineText: String? {
        let idx = currentLineIndex
        guard lyrics.indices.contains(idx) else { return nil }
        return lyrics[idx].text
    }

    // MARK: Flagship

    @ViewBuilder
    private func flagship(_ track: Track) -> some View {
        if store.settings.playerMode == "MINIMAL" && !preview {
            minimalFlagship(track)
        } else {
            ZStack(alignment: .bottom) {
                topArtwork(track)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .gesture(coverGestures(track: track))
                    .onLongPressGesture(minimumDuration: 0.45) {
                        if !preview { showStyles = true }
                    }
                    .onTapGesture {
                        if !preview && store.settings.playerMode == "COVER_LYRICS" {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                                lyricsExpanded.toggle()
                            }
                        }
                    }

                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(track.title).font(.title3.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                                Text(bitrateLabel(for: track, store: store))
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.5), lineWidth: 1))
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                            Text(track.artist).font(.body).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                        }
                        Spacer()
                        Button { store.toggleLike(track.id) } label: {
                            Image(systemName: store.isLiked(track.id) ? "heart.fill" : "heart")
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Color.white.opacity(0.12)))
                        }
                        .disabled(preview)
                        Button { onShowUpNext?() } label: {
                            Image(systemName: "list.music")
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Color.white.opacity(0.12)))
                        }
                        .disabled(preview)
                        Button { showStyles = true } label: {
                            Image(systemName: "chevron.up")
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Color.white.opacity(0.12)))
                        }
                        .disabled(preview)
                    }
                    progressView()
                    timesRow()
                    transportRow()
                    pillsRow()
                    Text(currentLineText ?? bitrateLabel(for: track, store: store))
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .onTapGesture {
                            if !preview && store.settings.playerMode == "COVER_LYRICS" { lyricsExpanded = true }
                        }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 26)
                .background(
                    LinearGradient(colors: [Color.black.opacity(0.0), Color.black.opacity(0.82)], startPoint: .top, endPoint: .bottom)
                )
            }
        }
    }

    @ViewBuilder
    private func topArtwork(_ track: Track) -> some View {
        if lyricsExpanded && !preview {
            SyncedLyricsListView(lyrics: lyrics, positionMs: Int(player.position * 1000)) { ms in
                player.seek(to: Double(ms) / 1000.0)
            }
            .padding(.bottom, 270)
        } else if useVideo, let videoURL = store.videoURL(for: track) {
            VideoPlayer(player: player.player)
        } else if store.settings.playerMode == "VIDEO_FIRST" && store.videoURL(for: track) == nil {
            ZStack {
                CoverView(track: track, size: 600, corner: 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .blur(radius: 18)
                Color.black.opacity(0.45)
                Text("No video for this song. The lyrics still play here.")
                    .foregroundStyle(.white)
                    .font(.body.weight(.medium))
                    .rotationEffect(.degrees(90))
            }
        } else {
            CoverView(track: track, size: 600, corner: 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func minimalFlagship(_ track: Track) -> some View {
        VStack(spacing: 18) {
            Spacer()
            CoverView(track: track, size: 190, corner: 28)
                .gesture(coverGestures(track: track))
                .onLongPressGesture(minimumDuration: 0.45) { showStyles = true }
            Text(track.title).font(.title2.weight(.bold)).foregroundStyle(.white).lineLimit(1)
            Text(track.artist).foregroundStyle(.secondary).lineLimit(1)
            progressView()
            timesRow()
            transportRow(iconSize: 44)
            pillsRow()
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    // MARK: Turntable

    private func turntable(_ track: Track) -> some View {
        ZStack {
            RadialGradient(colors: [Color(0xFF232328), Color(0xFF0B0B0D)], center: .center, startRadius: 50, endRadius: 520)
                .ignoresSafeArea()
            VStack {
                HStack {
                    ZStack {
                        Circle().fill(Color(0xFF0A0A0C)).frame(width: 330, height: 330)
                        ForEach([150, 135, 120, 105, 90], id: \.self) { d in
                            Circle().stroke(Color.white.opacity(0.10), lineWidth: 1).frame(width: CGFloat(d), height: CGFloat(d))
                        }
                        CoverView(track: track, size: 150, corner: 75)
                    }
                    .rotationEffect(.degrees(player.position * 0.18))
                    .offset(x: -90, y: 30)
                    .gesture(coverGestures(track: track))
                    .onLongPressGesture(minimumDuration: 0.45) { if !preview { showStyles = true } }
                    Spacer()
                    VStack(spacing: 12) {
                        sideButton(systemImage: store.isLiked(track.id) ? "heart.fill" : "heart") { store.toggleLike(track.id) }
                        sideButton(systemImage: "backward.fill") { player.previous() }
                        sideButton(systemImage: player.isPlaying ? "pause.fill" : "play.fill") { player.toggle() }
                        sideButton(systemImage: "forward.fill") { player.next() }
                    }
                    .padding(.trailing, 18)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Button { showStyles = true } label: {
                            Image(systemName: "chevron.up").foregroundStyle(.white)
                                .frame(width: 40, height: 40).background(Circle().fill(Color.white.opacity(0.12)))
                        }
                        .disabled(preview)
                        Text(track.title).font(.title3.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                        Text(bitrateLabel(for: track, store: store))
                            .font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.5), lineWidth: 1))
                    }
                    Text(track.artist).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            GeometryReader { geo in
                VStack(spacing: 0) {
                    Rectangle().fill(Color.white).frame(width: 3, height: geo.size.height * fraction)
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private func sideButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Color.white.opacity(0.12)))
        }
        .disabled(preview)
    }

    // MARK: iPod

    private func ipod(_ track: Track) -> some View {
        ZStack {
            Color(0xFFC9C9CF).ignoresSafeArea()
            VStack(spacing: 20) {
                Button { showStyles = true } label: {
                    Image(systemName: "chevron.down").foregroundStyle(Color(0xFF6E6E75)).font(.title3)
                }
                .disabled(preview)
                VStack(spacing: 10) {
                    HStack {
                        Text("Now Playing").font(.caption.weight(.bold)).foregroundStyle(Color(0xFF222228))
                        Spacer()
                        Image(systemName: "play.fill").font(.caption2).foregroundStyle(Color(0xFF2563EB))
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 3).stroke(Color(0xFF55555B), lineWidth: 1).frame(width: 22, height: 10)
                            RoundedRectangle(cornerRadius: 2).fill(Color(0xFFEF4444)).frame(width: 15, height: 6).padding(.leading, 2)
                        }
                    }
                    HStack(alignment: .top, spacing: 12) {
                        CoverView(track: track, size: 92, corner: 4)
                            .gesture(coverGestures(track: track))
                            .onLongPressGesture(minimumDuration: 0.45) { if !preview { showStyles = true } }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.title).font(.subheadline.weight(.bold)).foregroundStyle(Color(0xFF111116)).lineLimit(2)
                            Text(track.artist).font(.caption).foregroundStyle(Color(0xFF44444B)).lineLimit(1)
                            Text(track.title).font(.caption).foregroundStyle(Color(0xFF44444B)).lineLimit(1)
                        }
                        Spacer()
                    }
                    HStack(spacing: 10) {
                        Text(formatLcd(player.position)).font(.caption2).foregroundStyle(Color(0xFF222228))
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2).fill(Color(0xFFE3E3E7)).frame(height: 10)
                                RoundedRectangle(cornerRadius: 2).fill(Color(0xFF3B82F6)).frame(width: geo.size.width * fraction, height: 10)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { location in
                                if !preview { player.seekFraction(Double(location.x / max(geo.size.width, 1))) }
                            }
                        }
                        .frame(height: 18)
                        Text("-" + formatLcd(max(0, duration - player.position))).font(.caption2).foregroundStyle(Color(0xFF222228))
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                .padding(.horizontal, 18)

                ZStack {
                    Circle().fill(Color.white).frame(width: 244, height: 244)
                        .overlay(Circle().stroke(Color(0xFFB9B9BE), lineWidth: 1))
                    Text("MENU").font(.caption2.weight(.semibold)).foregroundStyle(Color(0xFF8A8A92))
                        .offset(y: -92)
                    Image(systemName: "backward.fill").foregroundStyle(Color(0xFF6E6E75)).offset(x: -92)
                    Image(systemName: "forward.fill").foregroundStyle(Color(0xFF6E6E75)).offset(x: 92)
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").foregroundStyle(Color(0xFF6E6E75)).offset(y: 92)
                    // Touch zones
                    VStack(spacing: 0) {
                        Button { showStyles = true } label: { Color.clear.frame(width: 150, height: 62) }
                            .disabled(preview)
                        HStack(spacing: 0) {
                            Button { player.previous() } label: { Color.clear.frame(width: 62, height: 120) }
                                .disabled(preview)
                            Button { player.toggle() } label: {
                                Circle().fill(Color(0xFFE4E4E8)).frame(width: 112, height: 112)
                            }
                            .disabled(preview)
                            Button { player.next() } label: { Color.clear.frame(width: 62, height: 120) }
                                .disabled(preview)
                        }
                        Button { player.toggle() } label: { Color.clear.frame(width: 150, height: 62) }
                            .disabled(preview)
                    }
                }
                Spacer()
            }
            .padding(18)
            .background(LinearGradient(colors: [Color(0xFFF2F2F4), Color(0xFFD4D4D9)], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 40))
            .padding(18)
        }
    }

    private func formatLcd(_ seconds: Double) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    // MARK: Poster

    private func poster(_ track: Track) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                CoverView(track: track, size: 600, corner: 0)
                    .frame(maxWidth: .infinity)
                    .frame(height: UIScreen.main.bounds.height * 0.42)
                    .clipped()
                    .gesture(coverGestures(track: track))
                    .onLongPressGesture(minimumDuration: 0.45) { if !preview { showStyles = true } }
                Button { showStyles = true } label: {
                    Image(systemName: "chevron.down").foregroundStyle(.white)
                        .frame(width: 40, height: 40).background(Circle().fill(Color.black.opacity(0.35)))
                }
                .disabled(preview)
                .padding(18)
                Path { path in
                    let w = UIScreen.main.bounds.width
                    let h = UIScreen.main.bounds.height * 0.42
                    path.move(to: CGPoint(x: 0, y: h * 0.92))
                    path.addQuadCurve(to: CGPoint(x: w, y: h * 0.95), control: CGPoint(x: w * 0.45, y: h * 0.62))
                }
                .stroke(Color.white.opacity(0.55), lineWidth: 2.5)
            }
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    if lyrics.isEmpty {
                        Text(track.title).font(.title.weight(.bold)).foregroundStyle(.white)
                        Text("No lyrics saved for this song yet.").foregroundStyle(.secondary)
                    } else {
                        let start = max(0, currentLineIndex)
                        ForEach(Array(lyrics.enumerated().dropFirst(start).prefix(4)), id: \.offset) { offset, line in
                            Text(line.text)
                                .font(.system(size: 26, weight: offset == 0 && currentLineIndex >= 0 ? .bold : .semibold))
                                .foregroundStyle(Color.white.opacity(offset == 0 ? 1 : (offset == 1 ? 0.65 : 0.35)))
                                .lineLimit(2)
                        }
                    }
                    Spacer()
                    Text(track.artist).foregroundStyle(.secondary)
                    Text(track.title).font(.title3.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                }
                VStack(spacing: 10) {
                    sideButton(systemImage: store.isLiked(track.id) ? "heart.fill" : "heart") { store.toggleLike(track.id) }
                    sideButton(systemImage: "backward.fill") { player.previous() }
                    sideButton(systemImage: player.isPlaying ? "pause.fill" : "play.fill") { player.toggle() }
                    sideButton(systemImage: "forward.fill") { player.next() }
                }
            }
            .padding(24)
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .background(Color.black)
    }

    // MARK: Timeline

    @ViewBuilder
    private func timeline(_ track: Track) -> some View {
        let hue = Double(abs(track.id.hashValue % 360)) / 360.0
        GeometryReader { geo in
            let big: CGFloat = min(84, geo.size.width / 4.3)
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        CoverView(track: track, size: 46, corner: 12)
                            .gesture(coverGestures(track: track))
                            .onLongPressGesture(minimumDuration: 0.45) { if !preview { showStyles = true } }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title).font(.body.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                            Text(track.artist).font(.subheadline).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                        }
                        Spacer()
                        Button { showStyles = true } label: {
                            Image(systemName: "chevron.down").foregroundStyle(.white)
                                .frame(width: 40, height: 40).background(Circle().fill(Color.white.opacity(0.25)))
                        }
                        .disabled(preview)
                    }
                    Spacer()
                    Text(formatTime(player.position))
                        .font(.system(size: big, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .padding(24)
                .frame(maxHeight: .infinity)
                .background(Color(hue: hue, saturation: 0.16, brightness: 0.62))

                VStack(alignment: .leading, spacing: 12) {
                    Text(formatTime(duration))
                        .font(.system(size: big, weight: .bold))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                    Spacer()
                    HStack(spacing: 14) {
                        Spacer()
                        sideButton(systemImage: "backward.fill") { player.previous() }
                        sideButton(systemImage: player.isPlaying ? "pause.fill" : "play.fill") { player.toggle() }
                        sideButton(systemImage: "forward.fill") { player.next() }
                        Spacer()
                    }
                    .padding(.bottom, 24)
                }
                .padding(24)
                .frame(maxHeight: .infinity)
                .background(Color(hue: hue, saturation: 0.20, brightness: 0.40))
            }
        }
    }

    // MARK: Cassette

    private func cassette(_ track: Track) -> some View {
        VStack(spacing: 20) {
            Spacer()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text((track.fileName as NSString).pathExtension.uppercased())
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(0xFFC8A97A))
                    Spacer()
                    Text("\(formatTime(player.position)) / \(formatTime(duration))")
                        .font(.caption)
                        .foregroundStyle(Color(0xFFC8A97A))
                }
                HStack(spacing: 20) {
                    CassetteReel(rotation: player.position * 0.18, size: 76)
                    Rectangle().fill(Color(0xFF6B543A)).frame(height: 3)
                    CassetteReel(rotation: player.position * 0.24, size: 54)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 22)
                .frame(height: 120)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color(0xFF120E0A)))
                Text(track.title).font(.title3.weight(.bold)).foregroundStyle(Color(0xFFF3E7D3)).lineLimit(1)
                Text(track.artist).foregroundStyle(Color(0xFFB59B78)).lineLimit(1)
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 28).fill(Color(0xFF2A2119)))
            .gesture(coverGestures(track: track))
            .onLongPressGesture(minimumDuration: 0.45) { if !preview { showStyles = true } }

            progressView()
                .tint(Color(0xFFF3E7D3))
            timesRow()
            HStack(spacing: 10) {
                sideButton(systemImage: store.isLiked(track.id) ? "heart.fill" : "heart") { store.toggleLike(track.id) }
                transportRow(iconSize: 44)
                sideButton(systemImage: "chevron.down") { showStyles = true }
            }
            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.top, 34)
        .background(LinearGradient(colors: [Color(0xFF211A14), Color(0xFF100D0A)], startPoint: .top, endPoint: .bottom))
    }

    // MARK: Orbit

    private func orbit(_ track: Track) -> some View {
        VStack(spacing: 18) {
            HStack {
                Spacer()
                Button { showStyles = true } label: {
                    Image(systemName: "chevron.down").foregroundStyle(.white)
                        .frame(width: 40, height: 40).background(Circle().fill(Color.white.opacity(0.12)))
                }
                .disabled(preview)
            }
            ZStack {
                Circle().stroke(Color.white.opacity(0.14), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: max(0.001, fraction))
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                CoverView(track: track, size: 240, corner: 999)
                    .gesture(coverGestures(track: track))
                    .onLongPressGesture(minimumDuration: 0.45) { if !preview { showStyles = true } }
            }
            .frame(width: 320, height: 320)
            Text(track.title).font(.title3.weight(.bold)).foregroundStyle(.white).lineLimit(1)
            Text("\(track.artist) · \(formatTime(player.position)) / \(formatTime(duration))")
                .foregroundStyle(.secondary).lineLimit(1)
            HStack(spacing: 10) {
                sideButton(systemImage: store.isLiked(track.id) ? "heart.fill" : "heart") { store.toggleLike(track.id) }
                transportRow(iconSize: 46)
                Button { let s = player.cycleSpeed(); store.showToast("Speed \(speedLabel(s))") } label: {
                    Text(speedLabel(player.speed)).font(.caption.weight(.bold)).foregroundStyle(.white)
                        .frame(width: 48, height: 48).background(Circle().fill(Color.white.opacity(0.12)))
                }
                .disabled(preview)
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 30)
        .background(Color(0xFF08080A))
    }

    // MARK: Duo

    private func duo(_ track: Track) -> some View {
        HStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                CoverView(track: track, size: 500, corner: 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .gesture(coverGestures(track: track))
                    .onLongPressGesture(minimumDuration: 0.45) { if !preview { showStyles = true } }
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title).font(.title3.weight(.bold)).foregroundStyle(.white)
                    Text(track.artist).foregroundStyle(.white.opacity(0.75))
                }
                .padding(18)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
            }
            VStack(alignment: .leading, spacing: 12) {
                if lyrics.isEmpty {
                    Text(track.title).font(.title3.weight(.bold)).foregroundStyle(.white)
                } else {
                    let start = max(0, currentLineIndex)
                    ForEach(Array(lyrics.enumerated().dropFirst(start).prefix(5)), id: \.offset) { offset, line in
                        Text(line.text)
                            .font(.system(size: 20, weight: offset == 0 ? .bold : .medium))
                            .foregroundStyle(Color.white.opacity(offset == 0 ? 1 : 0.38))
                            .lineLimit(3)
                    }
                }
                Spacer()
                progressView()
                timesRow()
                HStack(spacing: 8) {
                    sideButton(systemImage: store.isLiked(track.id) ? "heart.fill" : "heart") { store.toggleLike(track.id) }
                    sideButton(systemImage: "backward.fill") { player.previous() }
                    sideButton(systemImage: player.isPlaying ? "pause.fill" : "play.fill") { player.toggle() }
                    sideButton(systemImage: "forward.fill") { player.next() }
                    sideButton(systemImage: "chevron.down") { showStyles = true }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(0xFF111113))
        }
        .background(Color.black)
    }
}

private struct CassetteReel: View {
    var rotation: Double
    var size: CGFloat
    var body: some View {
        ZStack {
            Circle().stroke(Color(0xFFF3E7D3), lineWidth: 5).frame(width: size, height: size)
            Circle().fill(Color(0xFFF3E7D3)).frame(width: size * 0.32, height: size * 0.32)
            ForEach(0..<3, id: \.self) { i in
                Capsule()
                    .fill(Color(0xFFF3E7D3))
                    .frame(width: 6, height: size * 0.42)
                    .offset(y: -size * 0.26)
                    .rotationEffect(.degrees(Double(i) * 120))
            }
        }
        .rotationEffect(.degrees(rotation))
    }
}

struct WaveformSeekView: View {
    var fraction: Double
    var seedKey: String
    var isPlaying: Bool
    var onSeek: (Double) -> Void

    @State private var peaks: [CGFloat] = []

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                let count = 56
                let slot = size.width / CGFloat(count)
                for i in 0..<count {
                    let peak = peaks.indices.contains(i) ? peaks[i] : 0.4
                    let h = size.height * CGFloat(peak)
                    let played = fraction * Double(count) >= Double(i)
                    let rect = CGRect(x: CGFloat(i) * slot + slot * 0.2, y: (size.height - h) / 2, width: slot * 0.6, height: h)
                    context.fill(Path(roundedRect: rect, cornerRadius: slot * 0.3), with: .color(played ? .white : .white.opacity(0.28)))
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        onSeek(min(max(value.location.x / max(geo.size.width, 1), 0), 1))
                    }
            )
            .onTapGesture { location in
                onSeek(min(max(location.x / max(geo.size.width, 1), 0), 1))
            }
        }
        .onAppear { computePeaks() }
        .onChange(of: seedKey) { _, _ in computePeaks() }
    }

    private func computePeaks() {
        var state = UInt64(abs(seedKey.hashValue)) | 1
        peaks = (0..<56).map { _ in
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let v = Double((state >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
            return CGFloat(0.22 + v * 0.78)
        }
    }
}

struct SyncedLyricsListView: View {
    var lyrics: [LrcLine]
    var positionMs: Int
    var onSeek: (Int) -> Void

    @State private var scrolledTo: Int = -1

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(lyrics.enumerated()), id: \.offset) { index, line in
                        let active = index == currentIndex
                        Button {
                            onSeek(line.startMs)
                        } label: {
                            Text(line.text)
                                .font(.system(size: 30, weight: active ? .bold : .medium))
                                .foregroundStyle(active ? Color.white : Color.white.opacity(0.38))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 6)
                                .background(active ? Color.white.opacity(0.06) : Color.clear, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                        .id(index)
                    }
                }
                .padding(.vertical, 20)
            }
            .onChange(of: currentIndex) { _, newValue in
                if newValue >= 0 && newValue != scrolledTo {
                    scrolledTo = newValue
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                        proxy.scrollTo(newValue, anchor: .center)
                    }
                }
            }
        }
    }

    private var currentIndex: Int {
        var idx = -1
        for (i, line) in lyrics.enumerated() where positionMs >= line.startMs { idx = i }
        return idx
    }
}

private struct AsciiOverlayView: View {
    var position: Double
    var isPlaying: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(asciiText)
                .font(.system(size: 11, weight: .regular, design: .monospaced))
                .foregroundStyle(Color(red: 0, green: 1, blue: 0.25))
                .lineLimit(6)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(height: 118)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.88))
        .ignoresSafeArea(edges: .bottom)
    }

    private var asciiText: String {
        let chars = Array(" .:-=+*#%@")
        var result = ""
        let amp: Double = isPlaying ? 0.85 : 0.25
        for row in 0..<6 {
            for col in 0..<44 {
                let v = (0.5 + 0.5 * sin(position / 0.28 + Double(col) * 0.55 + Double(row) * 1.1)) * amp
                let idx = min(chars.count - 1, max(0, Int(v * Double(chars.count - 1))))
                result.append(chars[idx])
            }
            result.append("\n")
        }
        return result
    }
}

struct UpNextView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color(0xFF0B0B0D).ignoresSafeArea()
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Up Next").font(.title2.weight(.bold)).foregroundStyle(.white)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Color.white.opacity(0.12)))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    Text(player.queue.isEmpty ? "Queue is empty" : "Now playing \(player.queueIndex + 1) of \(player.queue.count)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                        .padding(.bottom, 12)
                    if player.queue.isEmpty {
                        EmptyStateView(title: "Nothing queued", bodyText: "Play a song and it will show up here.")
                            .frame(maxHeight: .infinity)
                    } else {
                        List {
                            ForEach(Array(player.queue.enumerated()), id: \.offset) { index, track in
                                let isCurrent = index == player.queueIndex
                                HStack(spacing: 12) {
                                    Text("\(index + 1)").foregroundStyle(.secondary).frame(width: 26)
                                    CoverView(track: track, size: 46, corner: 11)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(track.title)
                                            .font(.body.weight(isCurrent ? .bold : .semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                    if isCurrent {
                                        MiniEqualizerBars(playing: player.isPlaying)
                                    }
                                    Button { player.move(from: index, to: max(0, index - 1)) } label: {
                                        Image(systemName: "chevron.up")
                                    }
                                    .disabled(index == 0)
                                    Button { player.move(from: index, to: min(player.queue.count - 1, index + 1)) } label: {
                                        Image(systemName: "chevron.down")
                                    }
                                    .disabled(index == player.queue.count - 1)
                                    Button(role: .destructive) { player.removeAt(index) } label: {
                                        Image(systemName: "xmark")
                                    }
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                                .onTapGesture { player.playAt(index: index) }
                                .listRowBackground(isCurrent ? Color.white.opacity(0.08) : Color.clear)
                                .listRowSeparator(.hidden)
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct StylesView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer
    var onEdit: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    private let styles: [(key: String, label: String)] = [
        ("FLAGSHIP", "Flagship"),
        ("TURNTABLE", "Turntable"),
        ("IPOD", "iPod"),
        ("POSTER", "Poster"),
        ("TIMELINE", "Timeline"),
        ("CASSETTE", "Cassette"),
        ("ORBIT", "Orbit"),
        ("DUO", "Duo"),
    ]
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.white.opacity(0.12)))
                }
                Spacer()
                VStack(spacing: 2) {
                    Text("Styles").font(.headline).foregroundStyle(.white)
                    Text(styles.indices.contains(page) ? styles[page].label : "")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 0) {
                    Button {
                        store.forceVideoSource.toggle()
                    } label: {
                        Image(systemName: store.forceVideoSource ? "music.note" : "music.note")
                            .foregroundStyle(store.forceVideoSource ? .black : .white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(store.forceVideoSource ? Color.white : Color.clear))
                    }
                    Rectangle().fill(Color.white.opacity(0.25)).frame(width: 1, height: 22)
                    Button {
                        store.settings.lockRotation.toggle()
                        store.saveSettings()
                        SixAppDelegate.lockPortrait = store.settings.lockRotation
                    } label: {
                        Image(systemName: store.settings.lockRotation ? "lock.fill" : "lock.open")
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                    }
                }
                .padding(.horizontal, 6)
                .frame(height: 44)
                .background(Capsule().fill(Color.white.opacity(0.12)))
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)

            TabView(selection: $page) {
                ForEach(Array(styles.enumerated()), id: \.offset) { index, style in
                    PlayerView(previewStyle: style.key, preview: true)
                        .environmentObject(store)
                        .environmentObject(player)
                        .clipShape(RoundedRectangle(cornerRadius: 38))
                        .overlay(RoundedRectangle(cornerRadius: 38).stroke(Color.white.opacity(0.14), lineWidth: 1))
                        .padding(.horizontal, 34)
                        .padding(.vertical, 8)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .frame(maxHeight: .infinity)

            HStack(spacing: 14) {
                Button("Edit") {
                    dismiss()
                    onEdit?()
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(Color(0xFF2A2A2E)))
                .foregroundStyle(.white)

                Button("Set") {
                    guard styles.indices.contains(page) else { return }
                    store.settings.playerStyle = styles[page].key
                    store.saveSettings()
                    store.showToast("\(styles[page].label) style set")
                    dismiss()
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(Color(0xFF2A2A2E)))
                .foregroundStyle(.white)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.black)
        .onAppear {
            if let idx = styles.firstIndex(where: { $0.key == store.settings.playerStyle }) {
                page = idx
            }
        }
    }
}
