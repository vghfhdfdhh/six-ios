import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer
    var openPlayer: () -> Void

    @State private var query: String = ""
    @State private var selectedCollectionID: String?
    @State private var showCreateSheet = false
    @State private var createKind = "playlist"
    @State private var newCollectionName = ""
    @State private var editTrack: Track?
    @State private var showSortSheet = false
    @State private var addToTrack: Track?
    @State private var importLyricsFor: Track?
    @State private var showLrcImporter = false
    @State private var toastWork: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                header
                searchField
                transportRow
                if selectedCollection == nil {
                    collectionsRow
                }
                trackList
                Spacer().frame(height: 120)
            }
            .background(Color.black)
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showCreateSheet) { createSheet }
        .sheet(isPresented: $showSortSheet) { sortSheet }
        .sheet(item: $editTrack) { track in
            EditSongSheet(track: track)
                .environmentObject(store)
                .environmentObject(player)
        }
        .sheet(item: $addToTrack) { track in
            AddToCollectionSheet(track: track)
                .environmentObject(store)
        }
        .fileImporter(isPresented: $showLrcImporter, allowedContentTypes: [.plainText, .text]) { result in
            if case .success(let url) = result, let track = importLyricsFor {
                importLyrics(track: track, from: url)
            }
            importLyricsFor = nil
        }
    }

    private var selectedCollection: MusicCollection? {
        guard let id = selectedCollectionID else { return nil }
        return store.library.collections.first { $0.id == id }
    }

    private var baseTracks: [Track] {
        if let selectedCollection {
            return selectedCollection.trackIDs.compactMap { store.track(id: $0) }
        }
        return store.library.tracks
    }

    private var showTracks: [Track] {
        let filtered = baseTracks.filter {
            query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) || $0.artist.localizedCaseInsensitiveContains(query)
        }
        if selectedCollection != nil { return filtered }
        switch store.settings.sortMode {
        case "AZ":
            return filtered.sorted { $0.title.lowercased() < $1.title.lowercased() }
        case "MOST_PLAYED":
            return filtered.sorted {
                if $0.playCount != $1.playCount { return $0.playCount > $1.playCount }
                return $0.title.lowercased() < $1.title.lowercased()
            }
        case "LONGEST":
            return filtered.sorted { $0.duration > $1.duration }
        default:
            return filtered.sorted { $0.createdAt > $1.createdAt }
        }
    }

    @ViewBuilder
    private var header: some View {
        if let collection = selectedCollection {
            HStack(spacing: 12) {
                Button {
                    selectedCollectionID = nil
                } label: {
                    Image(systemName: "chevron.left").font(.title3.weight(.semibold))
                }
                .buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 2) {
                    Text(collection.name).font(.title2.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                    Text("\(collection.kind == "album" ? "Album" : "Playlist") · \(baseTracks.count) songs")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("Library")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
                Text("\(store.library.tracks.count) songs · \(totalMinutes) min to listen")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
        }
    }

    private var totalMinutes: Int {
        Int(store.library.tracks.reduce(0) { $0 + $1.duration } / 60)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Find a song by its title or artist", text: $query)
                .autocorrectionDisabled()
                .foregroundStyle(.white)
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Capsule().fill(Color.white.opacity(0.07)))
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
        .padding(.horizontal, 22)
        .padding(.top, 16)
    }

    private var transportRow: some View {
        HStack(spacing: 10) {
            Button {
                if let first = showTracks.first {
                    store.playTrack(first, queue: showTracks)
                    openPlayer()
                }
            } label: {
                Label("Play All", systemImage: "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .tint(.white)
            .foregroundStyle(.black)
            .background(Capsule().fill(Color.white.opacity(0.14)))

            Button {
                store.playShuffled(showTracks)
                openPlayer()
            } label: {
                Label("Shuffle", systemImage: "shuffle")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .tint(.white)
            .background(Capsule().fill(Color.white.opacity(0.08)))

            Spacer()
            Button {
                showSortSheet = true
            } label: {
                Label("Sort", systemImage: "arrow.up.arrow.down")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .tint(.white)
            .background(Capsule().fill(Color.white.opacity(0.08)))
        }
        .padding(.horizontal, 22)
        .padding(.top, 12)
    }

    @ViewBuilder
    private var collectionsRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Button {
                    createKind = "playlist"
                    newCollectionName = ""
                    showCreateSheet = true
                } label: {
                    Label("New playlist", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .background(Capsule().fill(Color.white.opacity(0.08)))

                Button {
                    createKind = "album"
                    newCollectionName = ""
                    showCreateSheet = true
                } label: {
                    Label("New album", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .background(Capsule().fill(Color.white.opacity(0.08)))
            }
            if !store.library.collections.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(store.library.collections) { collection in
                            Button {
                                selectedCollectionID = collection.id
                            } label: {
                                VStack(alignment: .leading, spacing: 10) {
                                    CoverView(
                                        track: collection.trackIDs.first.flatMap { store.track(id: $0) },
                                        coverFileName: collection.coverFileName,
                                        title: collection.name,
                                        size: 108,
                                        corner: 14
                                    )
                                    .frame(width: 108, height: 92)
                                    .clipped()
                                    Text(collection.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text("\(collection.kind == "album" ? "Album" : "Playlist") · \(collection.trackIDs.count)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 22).fill(Color(0xFF17171A)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 22)
                }
            }
        }
        .padding(.top, 16)
    }

    @ViewBuilder
    private var trackList: some View {
        if showTracks.isEmpty {
            EmptyStateView(
                title: selectedCollection != nil ? "No songs here yet" : "No songs yet",
                bodyText: selectedCollection != nil
                    ? "Use a song's menu in All Songs to add it here."
                    : "Save audio from TikTok on Home, or share a video straight to Six."
            )
            .frame(maxHeight: .infinity)
        } else if selectedCollection == nil && query.isEmpty && store.settings.sortMode == "AZ" {
            groupedList
        } else {
            List {
                ForEach(showTracks) { track in
                    trackRow(track)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 2, leading: 22, bottom: 2, trailing: 22))
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    private var groupedList: some View {
        let groups = Dictionary(grouping: showTracks) { track in
            let first = track.title.trimmingCharacters(in: .whitespaces).first?.uppercased() ?? "#"
            return first.first?.isLetter == true ? first : "#"
        }
        let letters = groups.keys.sorted()
        return List {
            ForEach(letters, id: \.self) { letter in
                Section {
                    ForEach(groups[letter] ?? []) { track in
                        trackRow(track)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 2, leading: 22, bottom: 2, trailing: 22))
                    }
                } header: {
                    Text(letter)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func trackRow(_ track: Track) -> some View {
        TrackRowView(track: track, isCurrent: track.id == player.currentTrack?.id) {
            store.playTrack(track, queue: showTracks)
            openPlayer()
        }
        .contextMenu {
            Button { store.playTrack(track, queue: showTracks); openPlayer() } label: { Label("Play", systemImage: "play.fill") }
            Button {
                player.playNext(track, url: store.url(for: track))
                store.showToast("Playing next")
            } label: { Label("Play Next", systemImage: "text.insert") }
            Button { fetchLyrics(track) } label: { Label("Fetch lyrics (saved offline)", systemImage: "music.note") }
            Button {
                importLyricsFor = track
                showLrcImporter = true
            } label: { Label("Import .lrc lyrics file", systemImage: "doc.badge.plus") }
            Button { editTrack = track } label: { Label("Edit song", systemImage: "pencil") }
            Button { addToTrack = track } label: { Label("Add to playlist", systemImage: "plus.circle") }
            if let source = track.sourceURL, source.contains("tiktok.com") {
                Button { redownload(track) } label: { Label("Re-download best quality", systemImage: "arrow.down.circle") }
            }
            if selectedCollection != nil {
                Button(role: .destructive) { removeFromCollection(track) } label: { Label("Remove from this list", systemImage: "minus.circle") }
            }
            ShareLink(item: store.url(for: track)) {
                Label("Share audio file", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive) { store.deleteTrack(track.id); store.showToast("Deleted \(track.title)") } label: {
                Label("Delete song", systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                store.deleteTrack(track.id)
            } label: { Label("Delete", systemImage: "trash") }
            Button {
                player.playNext(track, url: store.url(for: track))
                store.showToast("Playing next")
            } label: { Label("Next", systemImage: "text.insert") }
            .tint(.gray)
        }
    }

    private func removeFromCollection(_ track: Track) {
        guard let id = selectedCollectionID, let idx = store.library.collections.firstIndex(where: { $0.id == id }) else { return }
        store.library.collections[idx].trackIDs.removeAll { $0 == track.id }
        store.saveLibrary()
    }

    private func fetchLyrics(_ track: Track) {
        store.showToast("Finding lyrics…")
        Task {
            let text = await Downloader.fetchAndCacheLyrics(
                title: track.title,
                artist: track.artist,
                sidecar: Downloader.lyricsSidecarURL(for: track, store: store)
            )
            store.showToast(text != nil ? "Lyrics saved offline" : "No synced lyrics found for this song")
        }
    }

    private func importLyrics(track: Track, from url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let sidecar = Downloader.lyricsSidecarURL(for: track, store: store)
            try text.write(to: sidecar, atomically: true, encoding: .utf8)
            store.showToast("Lyrics saved offline for \(track.title)")
        } catch {
            store.showToast("Couldn't import lyrics")
        }
    }

    private func redownload(_ track: Track) {
        if store.settings.wifiOnly && !Downloader.isOnWifi() {
            store.showToast("Wi-Fi only is on — connect to Wi-Fi first")
            return
        }
        Task {
            store.showToast("Re-downloading at best quality…")
            do {
                let updated = try await Downloader.redownloadBest(track, store: store)
                store.updateTrack(updated)
                store.showToast("Saved at best quality")
            } catch {
                store.showToast(error.localizedDescription)
            }
        }
    }

    // MARK: Sheets

    private var createSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(createKind == "album" ? "New album" : "New playlist")
                .font(.title2.weight(.bold)).foregroundStyle(.white)
            TextField(createKind == "album" ? "Album name" : "Playlist name", text: $newCollectionName)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
            HStack(spacing: 12) {
                Button("Cancel") { showCreateSheet = false }
                    .buttonStyle(.bordered)
                Button("Create") {
                    let name = newCollectionName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    let collection = MusicCollection(id: "col-\(Downloader.newID())", name: name, kind: createKind)
                    store.library.collections.append(collection)
                    store.saveLibrary()
                    selectedCollectionID = collection.id
                    showCreateSheet = false
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)
            }
            Spacer()
        }
        .padding(24)
        .presentationDetents([.medium])
    }

    private var sortSheet: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sort by").font(.title2.weight(.bold)).foregroundStyle(.white)
            ForEach([("NEWEST", "Newest first"), ("AZ", "Title A–Z"), ("MOST_PLAYED", "Most played"), ("LONGEST", "Longest first")], id: \.0) { key, label in
                Button {
                    store.settings.sortMode = key
                    store.saveSettings()
                    showSortSheet = false
                } label: {
                    HStack {
                        Text(label).foregroundStyle(.white)
                        Spacer()
                        if store.settings.sortMode == key { Image(systemName: "checkmark").foregroundStyle(.white) }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(store.settings.sortMode == key ? 0.10 : 0.03)))
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(24)
        .presentationDetents([.medium])
    }
}

private struct EditSongSheet: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer
    var track: Track

    @State private var titleText: String = ""
    @State private var artistText: String = ""
    @State private var coverItem: PhotosPickerItem?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit song").font(.title2.weight(.bold)).foregroundStyle(.white)
            HStack(spacing: 16) {
                CoverView(track: store.track(id: track.id) ?? track, size: 76, corner: 16)
                VStack(spacing: 8) {
                    PhotosPicker(selection: $coverItem, matching: .images) {
                        Label("Change cover", systemImage: "photo")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16).padding(.vertical, 10)
                    }
                    .buttonStyle(.bordered)
                    if track.videoFileName != nil {
                        Button("Use video frame") { useVideoFrame() }
                            .buttonStyle(.bordered)
                    }
                }
            }
            TextField("Title", text: $titleText).textFieldStyle(.roundedBorder)
            TextField("Artist", text: $artistText).textFieldStyle(.roundedBorder)
            HStack(spacing: 12) {
                Button("Cancel") { dismiss() }.buttonStyle(.bordered)
                Button("Save") {
                    var updated = store.track(id: track.id) ?? track
                    let newTitle = titleText.trimmingCharacters(in: .whitespaces)
                    let newArtist = artistText.trimmingCharacters(in: .whitespaces)
                    if !newTitle.isEmpty { updated.title = newTitle }
                    if !newArtist.isEmpty { updated.artist = newArtist }
                    store.updateTrack(updated)
                    dismiss()
                    store.showToast("Song updated")
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)
            }
            Spacer()
        }
        .padding(24)
        .onAppear {
            titleText = track.title
            artistText = track.artist
        }
        .onChange(of: coverItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let name = PhotoPickerItemCopy.saveImageData(data, to: store.coversDir, prefix: "cover-\(track.id)") {
                    var updated = store.track(id: track.id) ?? track
                    updated.coverFileName = name
                    store.updateTrack(updated)
                    store.showToast("Cover updated")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func useVideoFrame() {
        guard let videoName = track.videoFileName else { return }
        let source = store.videosDir.appendingPathComponent(videoName)
        let dest = store.coversDir.appendingPathComponent("cover-\(track.id).jpg")
        if Downloader.extractCover(from: source, to: dest) {
            var updated = store.track(id: track.id) ?? track
            updated.coverFileName = dest.lastPathComponent
            store.updateTrack(updated)
            store.showToast("Cover updated from video")
        } else {
            store.showToast("Couldn't grab a frame")
        }
    }
}

private struct AddToCollectionSheet: View {
    @EnvironmentObject var store: AppStore
    var track: Track
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add to…").font(.title2.weight(.bold)).foregroundStyle(.white)
            if store.library.collections.isEmpty {
                Text("No playlists or albums yet. Create one in Library, then add songs from here.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.library.collections) { collection in
                    let already = collection.trackIDs.contains(track.id)
                    Button {
                        add(to: collection)
                    } label: {
                        HStack(spacing: 12) {
                            CoverView(
                                track: collection.trackIDs.first.flatMap { store.track(id: $0) },
                                coverFileName: collection.coverFileName,
                                title: collection.name,
                                size: 40,
                                corner: 10
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(collection.name).foregroundStyle(.white).font(.body.weight(.semibold)).lineLimit(1)
                                Text("\(collection.kind == "album" ? "Album" : "Playlist") · \(collection.trackIDs.count) songs")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if already { Text("Added").font(.caption).foregroundStyle(.secondary) }
                        }
                        .padding(10)
                    }
                    .buttonStyle(.plain)
                }
            }
            Button("Done") { dismiss() }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
            Spacer()
        }
        .padding(24)
        .presentationDetents([.medium, .large])
    }

    private func add(to collection: MusicCollection) {
        guard let idx = store.library.collections.firstIndex(where: { $0.id == collection.id }) else { return }
        let already = store.library.collections[idx].trackIDs.contains(track.id)
        if !already {
            store.library.collections[idx].trackIDs.append(track.id)
            if store.library.collections[idx].coverFileName == nil {
                store.library.collections[idx].coverFileName = track.coverFileName
            }
            store.saveLibrary()
        }
        store.showToast(already ? "Already in \(collection.name)" : "Added to \(collection.name)")
        dismiss()
    }
}
