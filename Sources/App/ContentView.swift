import SwiftUI
import UIKit

private enum DownloadSheetState {
    case resolving
    case choosing(ResolvedLink)
    case downloading(label: String)
    case error(String)
}

struct ContentView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer

    @State private var selectedTab = 0
    @State private var showPlayer = false
    @State private var showUpNext = false
    @State private var downloadState: DownloadSheetState?
    @State private var selectedStreamIndex = 0
    @State private var showDownloadSheet = false

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                HomeView(
                    onSaveLink: { resolveLink($0) },
                    onImportFile: { importFile($0) }
                )
                .tabItem {
                    Label {
                        Text(store.settings.navLabels ? "Home" : "")
                    } icon: {
                        Image(uiImage: UIImage(named: "SixLogo") ?? UIImage())
                    }
                }
                .tag(0)

                LibraryView(openPlayer: { showPlayer = true })
                    .tabItem {
                        Label {
                            Text(store.settings.navLabels ? "Library" : "")
                        } icon: { Image(systemName: "music.note.list") }
                    }
                    .tag(1)

                SupportView()
                    .tabItem {
                        Label {
                            Text(store.settings.navLabels ? "Support" : "")
                        } icon: { Image(systemName: "questionmark.circle") }
                    }
                    .tag(2)

                SettingsView()
                    .tabItem {
                        Label {
                            Text(store.settings.navLabels ? "Settings" : "")
                        } icon: { Image(systemName: "gearshape") }
                    }
                    .tag(3)

                if store.settings.devUnlocked {
                    SettingsView()
                        .tabItem {
                            Label {
                                Text(store.settings.navLabels ? "Developer" : "")
                            } icon: { Image(systemName: "chevron.left.forwardslash.chevron.right") }
                        }
                        .tag(4)
                }
            }
            .onChange(of: selectedTab) { _, newValue in
                if newValue == 4 { store.settingsTab = 5 }
            }
            .onChange(of: store.settings.devUnlocked) { _, unlocked in
                if !unlocked && selectedTab == 4 { selectedTab = 3 }
            }
            .onChange(of: player.currentTrack?.id) { _, _ in
                WidgetSync.save(store: store)
            }
            .onChange(of: player.isPlaying) { _, _ in
                WidgetSync.save(store: store)
                updateIdleTimer()
            }
            .onChange(of: store.settings.keepScreenOn) { _, _ in updateIdleTimer() }
            .onChange(of: showPlayer) { _, _ in updateIdleTimer() }

            if let track = player.currentTrack, !showPlayer {
                MiniPlayerView(track: track, onOpen: { showPlayer = true })
                    .padding(.horizontal, 14)
                    .padding(.bottom, 92)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(Color.white.opacity(0.94)))
                    .padding(.bottom, 176)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .task(id: toast) {
                        try? await Task.sleep(nanoseconds: 2_600_000_000)
                        if store.toastMessage == toast { store.toastMessage = nil }
                    }
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: player.currentTrack?.id)
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: showPlayer)
        .sheet(isPresented: $showPlayer) {
            PlayerView(onClose: { showPlayer = false }, onShowUpNext: { showUpNext = true }, onEditSettings: {
                showPlayer = false
                selectedTab = 3
                store.settingsTab = 1
            })
                .environmentObject(store)
                .environmentObject(player)
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showUpNext) {
            UpNextView()
                .environmentObject(store)
                .environmentObject(player)
        }
        .sheet(isPresented: $showDownloadSheet, onDismiss: {
            // Downloads keep running in the background if the sheet is dismissed.
        }) {
            downloadSheetContent
                .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: Binding(
            get: { !store.settings.tosAccepted || !store.settings.onboarded },
            set: { _ in }
        )) {
            if !store.settings.tosAccepted {
                TosView()
            } else {
                SignupView()
            }
        }
        .onOpenURL { url in handleOpenURL(url) }
        .onAppear { processShareInbox() }
        .onChange(of: store.settings.lockRotation) { _, locked in
            SixAppDelegate.lockPortrait = locked
            UIApplication.shared.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
    }

    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = store.settings.keepScreenOn && showPlayer && player.isPlaying
    }

    private func handleOpenURL(_ url: URL) {
        guard url.scheme == "sixios" else { return }
        switch url.host {
        case "toggle": player.toggle()
        case "next": player.next()
        case "prev": player.previous()
        case "open": showPlayer = true
        default: break
        }
    }

    // MARK: - Download flow

    private func resolveLink(_ input: String) {
        if store.settings.wifiOnly && !Downloader.isOnWifi() {
            store.showToast("Wi-Fi only is on — connect to Wi-Fi to download.")
            return
        }
        downloadState = .resolving
        showDownloadSheet = true
        Task {
            do {
                let resolved = try await TikTokResolver.resolve(input)
                selectedStreamIndex = 0
                downloadState = .choosing(resolved)
            } catch {
                downloadState = .error(error.localizedDescription)
            }
        }
    }

    private func startDownload(resolved: ResolvedLink, stream: ResolvedStream) {
        if store.settings.wifiOnly && !Downloader.isOnWifi() {
            downloadState = .error("Wi-Fi only is on — connect to Wi-Fi to download.")
            return
        }
        downloadState = .downloading(label: stream.label)
        Task {
            do {
                let track = try await Downloader.downloadResolved(resolved, stream: stream, store: store)
                store.addTrack(track)
                downloadState = nil
                showDownloadSheet = false
                store.showToast("Saved \(track.title)")
                Task {
                    _ = await Downloader.fetchAndCacheLyrics(
                        title: track.title,
                        artist: track.artist,
                        sidecar: Downloader.lyricsSidecarURL(for: track, store: store)
                    )
                }
            } catch {
                downloadState = .error(error.localizedDescription)
            }
        }
    }

    private func importFile(_ url: URL) {
        Task {
            do {
                let track = try await Downloader.importSharedFile(at: url, store: store)
                store.addTrack(track)
                store.showToast("Saved \(track.title)")
                Task {
                    _ = await Downloader.fetchAndCacheLyrics(
                        title: track.title,
                        artist: track.artist,
                        sidecar: Downloader.lyricsSidecarURL(for: track, store: store)
                    )
                }
            } catch {
                store.showToast(error.localizedDescription)
            }
        }
    }

    private func processShareInbox() {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ExportImport.appGroupID) else { return }
        let inbox = container.appendingPathComponent("inbox", isDirectory: true)
        let manifestURL = inbox.appendingPathComponent("pending.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let items = try? JSONDecoder().decode([PendingImport].self, from: data) else { return }
        try? FileManager.default.removeItem(at: manifestURL)
        for item in items {
            if item.kind == "url", let urlString = item.urlString {
                resolveLink(urlString)
            } else if let fileName = item.fileName {
                let fileURL = inbox.appendingPathComponent(fileName)
                if FileManager.default.fileExists(atPath: fileURL.path) {
                    importFile(fileURL)
                    try? FileManager.default.removeItem(at: fileURL)
                }
            }
        }
    }

    @ViewBuilder
    private var downloadSheetContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch downloadState {
            case .resolving:
                HStack(spacing: 14) {
                    ProgressView()
                    Text("Opening TikTok link…").font(.headline)
                }
                Text("Reading the public page to find its audio stream.")
                    .foregroundStyle(.secondary)
            case .choosing(let resolved):
                HStack(spacing: 14) {
                    CoverView(coverFileName: nil, title: resolved.title, size: 58)
                        .environmentObject(store)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(resolved.title).font(.headline).lineLimit(2)
                        Text([resolved.author, resolved.musicTitle].compactMap { $0 }.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Text("Choose quality").font(.headline)
                ForEach(Array(resolved.streams.enumerated()), id: \.offset) { index, stream in
                    Button {
                        selectedStreamIndex = index
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: selectedStreamIndex == index ? "largecircle.fill.circle" : "circle")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(stream.label).font(.body.weight(.medium))
                                Text(stream.hint).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(stream.ext.uppercased()).font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(selectedStreamIndex == index ? 0.10 : 0.03)))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    startDownload(resolved: resolved, stream: resolved.streams[selectedStreamIndex])
                } label: {
                    Text("Save audio")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)
            case .downloading(let label):
                HStack(spacing: 14) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Downloading · \(label)").font(.headline)
                        Text("Keep Six open until it finishes.").font(.caption).foregroundStyle(.secondary)
                    }
                }
            case .error(let message):
                Text("Couldn't save that").font(.title3.weight(.bold))
                Text(message).foregroundStyle(.secondary)
                Button("OK") {
                    downloadState = nil
                    showDownloadSheet = false
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)
            case nil:
                EmptyView()
            }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PendingImport: Codable {
    var kind: String
    var urlString: String?
    var fileName: String?
}

private struct MiniPlayerView: View {
    var track: Track
    var onOpen: () -> Void
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer

    var body: some View {
        HStack(spacing: 12) {
            if store.settings.miniShowArtwork {
                CoverView(track: track, size: 50, corner: 12)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(track.artist) — \(bitrateLabel(for: track, store: store))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if store.settings.miniShowSkip {
                Button { player.previous() } label: {
                    Image(systemName: "backward.fill").font(.title3)
                }
            }
            Button { player.toggle() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title2)
            }
            if store.settings.miniShowSkip {
                Button { player.next() } label: {
                    Image(systemName: "forward.fill").font(.title3)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: store.settings.miniLayout == "DOCKED" ? 20 : 999))
        .overlay(RoundedRectangle(cornerRadius: store.settings.miniLayout == "DOCKED" ? 20 : 999).stroke(Color.white.opacity(0.14), lineWidth: 1))
        .onTapGesture { onOpen() }
        .overlay(alignment: .bottom) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.white.opacity(0.15)).frame(height: 2)
                    Rectangle().fill(Color.white.opacity(0.85))
                        .frame(width: geo.size.width * progressFraction, height: 2)
                }
            }
            .frame(height: 2)
            .padding(.horizontal, 16)
        }
    }

    private var progressFraction: Double {
        guard player.duration > 0 else { return 0 }
        return min(max(player.position / player.duration, 0), 1)
    }
}
