import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer

    var onSaveLink: (String) -> Void
    var onImportFile: (URL) -> Void

    @State private var linkText: String = ""
    @State private var showFileImporter = false
    @State private var shareItem: ShareItem?
    @State private var statsPage = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    ticketCard
                    Text("swipe down here!!")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.top, 12)
                    actionSheet
                    statsSection
                    saveSection
                    listeningSection
                    recentSection
                    Spacer().frame(height: 150)
                }
            }
            .background(Color.black)
            .toolbar(.hidden, for: .navigationBar)
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.movie, .audio]) { result in
            if case .success(let url) = result {
                onImportFile(url)
            }
        }
        .sheet(item: $shareItem) { item in
            ActivityShareSheet(items: [item.url])
        }
    }

    // MARK: Ticket

    private var ticketCard: some View {
        let hasBanner = store.settings.bannerFile != nil && store.settings.bannerKind != "VIDEO" && store.settings.bannerKind != "NONE"
        return ZStack(alignment: .trailing) {
            ZStack {
                if hasBanner, let banner = store.settings.bannerFile,
                   let image = UIImage(contentsOfFile: store.assetsDir.appendingPathComponent(banner).path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                    Color.black.opacity(0.35)
                } else {
                    RoundedRectangle(cornerRadius: 34).fill(Color(0xFF17171A))
                }
                Image("SixLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(14)
                HStack(spacing: 18) {
                    avatarCircle
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.settings.username.isEmpty ? "six user" : store.settings.username)
                            .font(.system(size: store.settings.username.count > 9 ? 30 : 38, weight: .black))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(joinedDateText)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.leading, 24)
                Text("USR #\(store.settings.userIDNumber.isEmpty ? "0000000000" : store.settings.userIDNumber)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 52)
                    .padding(.bottom, 16)
            }
            .frame(height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 34))
            .overlay(RoundedRectangle(cornerRadius: 34).stroke(Color.white.opacity(0.08), lineWidth: 1))
            .onTapGesture {
                store.settingsTab = 3
            }

            Text("SIX  SIX")
                .font(.system(size: 15, weight: .black))
                .tracking(3)
                .foregroundStyle(.white)
                .rotationEffect(.degrees(-90))
                .frame(width: 38)
                .background(Color.white.opacity(0.06))
                .frame(height: 150)
        }
        .padding(.horizontal, 26)
        .padding(.top, 12)
    }

    private var avatarCircle: some View {
        ZStack {
            Circle().fill(Color(0xFFD9D9D9))
            if let avatar = store.settings.avatarFile,
               let image = UIImage(contentsOfFile: store.assetsDir.appendingPathComponent(avatar).path) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(store.settings.username.trimmingCharacters(in: .whitespaces).first.map(String.init)?.uppercased() ?? "S")
                    .font(.title.weight(.bold))
                    .foregroundStyle(Color(0xFF55555B))
            }
        }
        .frame(width: 96, height: 96)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.black, lineWidth: 2))
    }

    private var joinedDateText: String {
        let date = store.settings.joinedAt > 0 ? Date(timeIntervalSince1970: store.settings.joinedAt) : Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd/yy"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.string(from: date)
    }

    // MARK: Action sheet

    private var actionSheet: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("What you want to do?")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
            HStack(spacing: 12) {
                HomeActionCard(label: "Open settings", systemImage: "gearshape") {
                    store.settingsTab = 0
                }
                HomeActionCard(label: "Listening stats", systemImage: "chart.line.uptrend.xyaxis") {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                        // stats section is directly below; proxy scroll via tab-independent anchor is best-effort in a plain ScrollView
                    }
                    store.showToast("Stats are just below")
                }
            }
            Button {
                store.settingsTab = 4
            } label: {
                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20).fill(Color.black)
                        Image("SixLogo").resizable().scaledToFit().frame(width: 48, height: 48)
                    }
                    .frame(width: 64, height: 64)
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.14), lineWidth: 1))
                    Text("Six Store")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.secondary)
                }
                .padding(18)
                .frame(height: 104)
                .background(RoundedRectangle(cornerRadius: 28).fill(Color(0xFF17171A)))
                .overlay(RoundedRectangle(cornerRadius: 28).stroke(Color.white.opacity(0.07), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(26)
        .padding(.top, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 40)
                .fill(Color(0xFF0B0B0D))
                .ignoresSafeArea(edges: [.leading, .trailing])
        )
        .padding(.top, 18)
    }

    // MARK: Stats

    private var statsSection: some View {
        Group {
            if store.settings.showStats {
                VStack(alignment: .leading, spacing: 14) {
                    Text("six stuff")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 26)
                    TabView(selection: $statsPage) {
                        StatCardView(title: "Total listens", period: "ALL TIME", plays: store.stats().allPlays, hours: store.stats().allMinutes / 60).tag(0)
                        StatCardView(title: "Total listens", period: "THIS MONTH", plays: store.stats().monthPlays, hours: store.stats().monthMinutes / 60).tag(1)
                        StatCardView(title: "Total listens", period: "THIS WEEK", plays: store.stats().weekPlays, hours: store.stats().weekMinutes / 60).tag(2)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .always))
                    .frame(height: 190)
                    .padding(.horizontal, 26)
                    HStack {
                        Spacer()
                        Button {
                            Task {
                                let file = StatsPhoto.generate(store: store)
                                shareItem = ShareItem(url: file)
                            }
                        } label: {
                            Label("Share stats", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(.white)
                        .foregroundStyle(.black)
                        .background(Capsule().fill(Color.white.opacity(0.14)))
                    }
                    .padding(.horizontal, 26)
                }
                .padding(.top, 28)
            }
        }
    }

    // MARK: Save

    private var saveSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Save TikTok audio")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
            Text("Paste a TikTok link, or share a video to Six. Pick a quality, save, done.")
                .font(.body)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                TextField("Paste TikTok link…", text: $linkText)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Paste") {
                    if let pasted = UIPasteboard.general.string {
                        linkText = pasted
                    }
                }
                .buttonStyle(.bordered)
            }
            HStack(spacing: 12) {
                Button {
                    if !linkText.trimmingCharacters(in: .whitespaces).isEmpty {
                        onSaveLink(linkText)
                    }
                } label: {
                    Label("Save audio", systemImage: "arrow.down.circle")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)

                Button {
                    showFileImporter = true
                } label: {
                    Text("Import file")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 30)
    }

    // MARK: Listening / recent

    private var listeningSection: some View {
        Group {
            if store.settings.showListeningTo {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Listening to")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 26)
                    let recentIDs = Array(store.library.playEvents.reversed().map(\.trackID).uniqued())
                    let recent = recentIDs.compactMap { store.track(id: $0) }
                    let shown = recent.isEmpty ? Array(store.library.tracks.sorted { $0.createdAt > $1.createdAt }.prefix(12)) : Array(recent.prefix(12))
                    if shown.isEmpty {
                        Text("Songs you save and play will show up here.")
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 26)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(shown) { track in
                                    Button {
                                        store.playTrack(track, queue: store.library.tracks)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            CoverView(track: track, size: 150, corner: 26)
                                            Text(track.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                                            Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        .frame(width: 150)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 26)
                        }
                    }
                }
                .padding(.top, 30)
            }
        }
    }

    private var recentSection: some View {
        Group {
            if store.settings.showRecent {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Recent downloads")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                    Text("\(store.library.tracks.count) songs in your library")
                        .foregroundStyle(.secondary)
                    if store.library.tracks.isEmpty {
                        EmptyStateView(title: "Nothing saved yet", bodyText: "Paste a TikTok link above or share a video to Six.\nYour downloaded songs will live here — offline, always.")
                            .padding(.vertical, 8)
                    } else {
                        ForEach(Array(store.library.tracks.sorted { $0.createdAt > $1.createdAt }.prefix(6))) { track in
                            TrackRowView(track: track, isCurrent: track.id == player.currentTrack?.id) {
                                store.playTrack(track, queue: store.library.tracks)
                            }
                        }
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 30)
            }
        }
    }
}

private struct HomeActionCard: View {
    var label: String
    var systemImage: String
    var onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 30))
                    .foregroundStyle(.white)
                Spacer()
                Text(label)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 28).fill(Color(0xFF17171A)))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct StatCardView: View {
    var title: String
    var period: String
    var plays: Int
    var hours: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 10) {
                Text(title).font(.title3.weight(.bold)).foregroundStyle(.white)
                Text(period).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            HStack(alignment: .bottom, spacing: 8) {
                Text("\(plays)")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundStyle(Color(0xFF8E8E96))
                Text("Song")
                    .font(.title3)
                    .foregroundStyle(Color(0xFF8E8E96))
                    .padding(.bottom, 10)
                Spacer().frame(width: 18)
                Text("\(hours)")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundStyle(Color(0xFF8E8E96))
                Text(hours == 1 ? "Hour" : "Hours")
                    .font(.title3)
                    .foregroundStyle(Color(0xFF8E8E96))
                    .padding(.bottom, 10)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 30).fill(Color(0xFF17171A)))
        .overlay(RoundedRectangle(cornerRadius: 30).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }
}

struct TrackRowView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer
    var track: Track
    var isCurrent: Bool = false
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                CoverView(track: track, size: 52, corner: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.body.weight(isCurrent ? .bold : .semibold))
                        .foregroundStyle(isCurrent ? Color.white : Color.white.opacity(0.92))
                        .lineLimit(1)
                    Text("\(track.artist) • \(bitrateLabel(for: track, store: store)) • \(formatTime(track.duration))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                if isCurrent {
                    MiniEqualizerBars(playing: player.isPlaying)
                }
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MiniEqualizerBars: View {
    var playing: Bool = true
    @State private var phase: Double = 0

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white)
                    .frame(width: 3.5, height: barHeight(i))
            }
        }
        .frame(width: 18, height: 16, alignment: .bottom)
        .onAppear {
            withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                phase = 6.283
            }
        }
    }

    private func barHeight(_ i: Int) -> CGFloat {
        if !playing { return 5 }
        let v = 0.35 + 0.6 * abs(sin(phase + Double(i) * 1.4))
        return CGFloat(16 * v)
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
