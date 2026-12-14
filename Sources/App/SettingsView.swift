import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import AVKit

struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var player: AudioPlayer

    @State private var showStyles = false
    @State private var confirmReset = false
    @State private var confirmClear = false
    @State private var shareItem: ShareItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Settings")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.top, 18)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        tabCard(title: "Customization", systemImage: "slider.horizontal.3", tab: 0)
                        tabCard(title: "Audio", systemImage: "music.note", tab: 1)
                        tabCard(title: "Downloads", systemImage: "arrow.down.circle", tab: 2)
                        tabCard(title: "Profile", systemImage: "person.crop.circle", tab: 3)
                        tabCard(title: "Data", systemImage: "externaldrive", tab: 4)
                        developerCard
                    }
                    .padding(.horizontal, 22)

                    Group {
                        switch store.settingsTab {
                        case 0: customizationSection
                        case 1: audioSection
                        case 2: downloadsSection
                        case 3: profileSection
                        case 4: dataSection
                        case 5: developerSection
                        default: customizationSection
                        }
                    }
                    .animation(.spring(response: 0.45, dampingFraction: 0.85), value: store.settingsTab)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .padding(.horizontal, 22)

                    Text("Six 1.0.0\nCopyright (c) t.me/presssix. All rights reserved.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 150)
                }
            }
            .background(Color.black)
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showStyles) {
            StylesView(onEdit: {
                showStyles = false
                store.settingsTab = 1
            })
            .environmentObject(store)
            .environmentObject(player)
        }
        .sheet(item: $shareItem) { item in
            ActivityShareSheet(items: [item.url])
        }
        .alert("Reset settings?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) {
                var kept = store.settings
                let profile = (kept.username, kept.userIDNumber, kept.joinedAt, kept.avatarFile, kept.bannerFile, kept.bannerKind, kept.tosAccepted, kept.onboarded, kept.devUnlocked)
                kept = SixSettings()
                kept.username = profile.0
                kept.userIDNumber = profile.1
                kept.joinedAt = profile.2
                kept.avatarFile = profile.3
                kept.bannerFile = profile.4
                kept.bannerKind = profile.5
                kept.tosAccepted = profile.6
                kept.onboarded = profile.7
                kept.devUnlocked = profile.8
                store.settings = kept
                store.saveSettings()
                store.showToast("Settings reset")
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Clear all data?", isPresented: $confirmClear) {
            Button("Clear everything", role: .destructive) {
                store.clearAllData()
                store.showToast("All data cleared")
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func tabCard(title: String, systemImage: String, tab: Int) -> some View {
        let selected = store.settingsTab == tab
        return Button {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                store.settingsTab = tab
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 26))
                    .foregroundStyle(selected ? .black : .white)
                Spacer()
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(selected ? .black : .white)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 28).fill(selected ? Color.white : Color(0xFF17171A)))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(selected ? Color.white : Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var developerCard: some View {
        let selected = store.settingsTab == 5
        return Button {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                store.settingsTab = 5
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image("SixLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .colorMultiply(selected ? .black : .white)
                Spacer()
                Text("Developer")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(selected ? .black : .white)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 28).fill(selected ? Color.white : Color(0xFF17171A)))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(selected ? Color.white : Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: Sections

    private var profileSection: some View {
        SettingsSectionCard(title: "Profile") {
            ProfileEditorView()
        }
    }

    private var customizationSection: some View {
        VStack(spacing: 18) {
            SettingsSectionCard(title: "Appearance") {
                fontPickerRow
                sliderRow(title: "Text size", valueText: "\(Int(store.settings.textScale * 100))%") {
                    Slider(value: Binding(
                        get: { store.settings.textScale },
                        set: { store.settings.textScale = $0; store.saveSettings() }
                    ), in: 0.85...1.35)
                }
                backgroundRows
                sliderRow(title: "Background dim", valueText: "\(Int(store.settings.backgroundDim * 100))%") {
                    Slider(value: Binding(
                        get: { store.settings.backgroundDim },
                        set: { store.settings.backgroundDim = $0; store.saveSettings() }
                    ), in: 0.15...0.9)
                }
                Text("Glass style").font(.body.weight(.semibold)).foregroundStyle(.white).padding(.top, 10)
                radioRow(label: "Liquid Glass", hint: "Refraction glass edges, like iOS", selected: store.settings.glassMode == "LIQUID") {
                    store.settings.glassMode = "LIQUID"; store.saveSettings()
                }
                radioRow(label: "Frosted Glass", hint: "Soft blur, no refraction edge", selected: store.settings.glassMode == "FROSTED") {
                    store.settings.glassMode = "FROSTED"; store.saveSettings()
                }
                radioRow(label: "Custom colour", hint: "Your accent colour as the glass tint", selected: store.settings.glassMode == "CUSTOM") {
                    store.settings.glassMode = "CUSTOM"; store.saveSettings()
                }
                sliderRow(title: "Blur intensity", valueText: "\(Int(store.settings.blurRadius))dp") {
                    Slider(value: Binding(
                        get: { store.settings.blurRadius },
                        set: { store.settings.blurRadius = $0; store.saveSettings() }
                    ), in: 4...48)
                }
                sliderRow(title: "Glass tint", valueText: "\(Int(store.settings.tintOpacity * 100))%") {
                    Slider(value: Binding(
                        get: { store.settings.tintOpacity },
                        set: { store.settings.tintOpacity = $0; store.saveSettings() }
                    ), in: 0...1)
                }
                Text("Accent colour").font(.body.weight(.semibold)).foregroundStyle(.white).padding(.top, 10)
                accentDots
                toggleRow(title: "Tab labels", subtitle: "Names under the bottom-bar icons", isOn: Binding(
                    get: { store.settings.navLabels },
                    set: { store.settings.navLabels = $0; store.saveSettings() }
                ))
                Text("Home sections").font(.body.weight(.semibold)).foregroundStyle(.white).padding(.top, 10)
                toggleRow(title: "Listening stats", isOn: Binding(get: { store.settings.showStats }, set: { store.settings.showStats = $0; store.saveSettings() }))
                toggleRow(title: "Listening to row", isOn: Binding(get: { store.settings.showListeningTo }, set: { store.settings.showListeningTo = $0; store.saveSettings() }))
                toggleRow(title: "Recent downloads", isOn: Binding(get: { store.settings.showRecent }, set: { store.settings.showRecent = $0; store.saveSettings() }))
            }
        }
    }

    private var fontPickerRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Font").font(.body.weight(.semibold)).foregroundStyle(.white)
            Picker("Font", selection: Binding(
                get: { store.settings.fontChoice },
                set: { store.settings.fontChoice = $0; store.saveSettings() }
            )) {
                Text("System sans").tag("SYSTEM")
                Text("Serif").tag("SERIF")
                Text("Monospace").tag("MONO")
                Text("Custom file").tag("CUSTOM")
            }
            .pickerStyle(.segmented)
            if store.settings.fontChoice == "CUSTOM" {
                Text(store.settings.customFontFile.map { "Custom font: \($0)" } ?? "Pick a .ttf/.otf font file in Profile tools below.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private var backgroundRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("App background").font(.body.weight(.semibold)).foregroundStyle(.white)
            Text(backgroundSummary)
                .font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                PhotosPicker(selection: $backgroundPhotoItem, matching: .any(of: [.images, .videos])) {
                    Text("Pick background").font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(.white)
                if store.settings.backgroundKind != "NONE" {
                    Button("Clear") {
                        store.settings.backgroundFile = nil
                        store.settings.backgroundKind = "NONE"
                        store.saveSettings()
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)
                }
            }
        }
        .padding(.vertical, 6)
        .onChange(of: backgroundPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                let isVideo = newItem.supportedContentTypes.contains(where: { $0.conforms(to: .movie) })
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    let prefix = isVideo ? "bg-video" : "bg-image"
                    if let name = PhotoPickerItemCopy.saveImageData(data, to: store.assetsDir, prefix: prefix) {
                        store.settings.backgroundFile = name
                        store.settings.backgroundKind = isVideo ? "VIDEO" : (data.starts(with: [0x47, 0x49, 0x46]) ? "GIF" : "PHOTO")
                        store.saveSettings()
                        store.showToast("Background set")
                    }
                }
            }
        }
    }

    @State private var backgroundPhotoItem: PhotosPickerItem?

    private var backgroundSummary: String {
        switch store.settings.backgroundKind {
        case "NONE": return "Default dark background"
        case "VIDEO": return "Video · \(store.settings.backgroundFile ?? "")"
        case "GIF": return "GIF · \(store.settings.backgroundFile ?? "")"
        default: return "Photo · \(store.settings.backgroundFile ?? "")"
        }
    }

    private var accentDots: some View {
        let names = ["BLUE", "PURPLE", "PINK", "RED", "ORANGE", "GREEN", "TEAL", "WHITE"]
        return HStack(spacing: 10) {
            ForEach(names, id: \.self) { name in
                let selected = store.settings.accentName == name
                Button {
                    store.settings.accentName = name
                    store.saveSettings()
                } label: {
                    Circle()
                        .fill(accentColor(name))
                        .frame(width: 36, height: 36)
                        .overlay(Circle().stroke(selected ? Color.white : Color.white.opacity(0.35), lineWidth: selected ? 3 : 1))
                        .overlay {
                            if selected { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.black) }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 8)
    }

    private func accentColor(_ name: String) -> Color {
        switch name {
        case "PURPLE": return Color(red: 0.75, green: 0.35, blue: 0.95)
        case "PINK": return Color(red: 1, green: 0.22, blue: 0.37)
        case "RED": return Color(red: 1, green: 0.27, blue: 0.23)
        case "ORANGE": return Color(red: 1, green: 0.62, blue: 0.04)
        case "GREEN": return Color(red: 0.19, green: 0.82, blue: 0.35)
        case "TEAL": return Color(red: 0.25, green: 0.80, blue: 0.88)
        case "WHITE": return .white
        default: return Color(red: 0, green: 0.57, blue: 1)
        }
    }

    private var audioSection: some View {
        SettingsSectionCard(title: "Audio") {
            Text("Default player mode").font(.body.weight(.semibold)).foregroundStyle(.white).padding(.top, 8)
            radioRow(label: "Video-first", hint: "The shared/downloaded video fills the player when one exists", selected: store.settings.playerMode == "VIDEO_FIRST") {
                store.settings.playerMode = "VIDEO_FIRST"; store.saveSettings()
            }
            radioRow(label: "Cover Art + Lyrics", hint: "Big cover with synced, offline lyrics", selected: store.settings.playerMode == "COVER_LYRICS") {
                store.settings.playerMode = "COVER_LYRICS"; store.saveSettings()
            }
            radioRow(label: "Minimal Audio", hint: "Just the song, waveform and controls", selected: store.settings.playerMode == "MINIMAL") {
                store.settings.playerMode = "MINIMAL"; store.saveSettings()
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Player style").font(.body.weight(.semibold)).foregroundStyle(.white)
                    Text("8 styles to pick from").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(store.settings.playerStyle) { showStyles = true }
                    .buttonStyle(.bordered)
                    .tint(.white)
            }
            .padding(.vertical, 10)

            Text("Progress bar style").font(.body.weight(.semibold)).foregroundStyle(.white)
            radioRow(label: "Interactive waveform", selected: store.settings.progressStyle == "WAVEFORM") {
                store.settings.progressStyle = "WAVEFORM"; store.saveSettings()
            }
            radioRow(label: "Thick pill bar", selected: store.settings.progressStyle == "PILL") {
                store.settings.progressStyle = "PILL"; store.saveSettings()
            }
            radioRow(label: "Thin minimal line", selected: store.settings.progressStyle == "THIN") {
                store.settings.progressStyle = "THIN"; store.saveSettings()
            }

            Text("Default loop").font(.body.weight(.semibold)).foregroundStyle(.white).padding(.top, 8)
            radioRow(label: "Off", selected: store.settings.loopMode == "OFF") {
                store.settings.loopMode = "OFF"; store.saveSettings(); player.applyLoop("OFF")
            }
            radioRow(label: "Loop playlist", selected: store.settings.loopMode == "ALL") {
                store.settings.loopMode = "ALL"; store.saveSettings(); player.applyLoop("ALL")
            }
            radioRow(label: "Loop this song", selected: store.settings.loopMode == "ONE") {
                store.settings.loopMode = "ONE"; store.saveSettings(); player.applyLoop("ONE")
            }

            Text("Default speed").font(.body.weight(.semibold)).foregroundStyle(.white).padding(.top, 8)
            ForEach([1.0, 1.25, 1.5, 2.0], id: \.self) { speed in
                radioRow(label: speedLabel(speed), selected: store.settings.speed == speed) {
                    store.settings.speed = speed; store.saveSettings(); player.setSpeed(Float(speed))
                }
            }

            Text("Mini-player").font(.body.weight(.semibold)).foregroundStyle(.white).padding(.top, 8)
            radioRow(label: "Floating glass pill", selected: store.settings.miniLayout == "FLOATING") {
                store.settings.miniLayout = "FLOATING"; store.saveSettings()
            }
            radioRow(label: "Docked bar", selected: store.settings.miniLayout == "DOCKED") {
                store.settings.miniLayout = "DOCKED"; store.saveSettings()
            }
            toggleRow(title: "Show artwork in mini-player", isOn: Binding(get: { store.settings.miniShowArtwork }, set: { store.settings.miniShowArtwork = $0; store.saveSettings() }))
            toggleRow(title: "Show skip buttons in mini-player", isOn: Binding(get: { store.settings.miniShowSkip }, set: { store.settings.miniShowSkip = $0; store.saveSettings() }))
            toggleRow(title: "Keep screen on", subtitle: "While the player is open and playing", isOn: Binding(get: { store.settings.keepScreenOn }, set: { store.settings.keepScreenOn = $0; store.saveSettings() }))
            toggleRow(title: "Lock rotation", subtitle: "Portrait lock while the player is open", isOn: Binding(get: { store.settings.lockRotation }, set: { store.settings.lockRotation = $0; store.saveSettings() }))
        }
    }

    private var downloadsSection: some View {
        SettingsSectionCard(title: "Downloads") {
            Text("Default quality — the sheet still lets you choose per download.")
                .font(.subheadline).foregroundStyle(.secondary).padding(.top, 8)
            radioRow(label: "Source quality", hint: "The exact audio stream TikTok serves", selected: store.settings.downloadQuality == "SOURCE") {
                store.settings.downloadQuality = "SOURCE"; store.saveSettings()
            }
            radioRow(label: "High", hint: "Best video stream, audio extracted (larger)", selected: store.settings.downloadQuality == "HIGH") {
                store.settings.downloadQuality = "HIGH"; store.saveSettings()
            }
            radioRow(label: "Medium", hint: "Original audio stream", selected: store.settings.downloadQuality == "MEDIUM") {
                store.settings.downloadQuality = "MEDIUM"; store.saveSettings()
            }
            radioRow(label: "Data saver", hint: "Original audio stream, kept offline", selected: store.settings.downloadQuality == "SAVER") {
                store.settings.downloadQuality = "SAVER"; store.saveSettings()
            }
            toggleRow(title: "Wi-Fi only downloads", subtitle: "Never download over mobile data", isOn: Binding(get: { store.settings.wifiOnly }, set: { store.settings.wifiOnly = $0; store.saveSettings() }))
        }
    }

    private var dataSection: some View {
        SettingsSectionCard(title: "Data") {
            BackupControlsView(shareItem: $shareItem)
            Divider().background(Color.white.opacity(0.12))
            HStack(spacing: 10) {
                Button("View Terms") {
                    store.settings.tosAccepted = false
                    store.saveSettings()
                }
                .buttonStyle(.bordered).tint(.white)
                Button("Reset settings") { confirmReset = true }
                    .buttonStyle(.bordered).tint(.white)
            }
            .padding(.vertical, 8)
            Button(role: .destructive) { confirmClear = true } label: {
                Text("Clear all data").font(.body.weight(.semibold))
            }
            Text("Clears your library, downloads, profile and listening stats from this device.")
                .font(.caption).foregroundStyle(.secondary)
                .padding(.bottom, 10)
        }
    }

    private var developerSection: some View {
        Group {
            if store.settings.devUnlocked {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Unlocked").font(.body.weight(.semibold)).foregroundStyle(.white)
                        Spacer()
                        Button("Lock panel") {
                            DevState.shared.resetAll()
                            player.setSpeed(Float(store.settings.speed))
                            store.settings.devUnlocked = false
                            store.saveSettings()
                            store.showToast("Developer Panel locked")
                        }
                        .buttonStyle(.bordered).tint(.white)
                    }
                    DevPanelView()
                        .environmentObject(store)
                        .environmentObject(player)
                }
            } else {
                DeveloperGateView()
            }
        }
    }

    // MARK: shared rows

    private func radioRow(label: String, hint: String? = nil, selected: Bool, onSelect: @escaping () -> Void) -> some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.body.weight(.semibold)).foregroundStyle(.white)
                    if let hint {
                        Text(hint).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? .white : .secondary)
            }
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggleRow(title: String, subtitle: String? = nil, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(.white)
                if let subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Toggle("", isOn: isOn).labelsHidden().tint(.white)
        }
        .padding(.vertical, 9)
    }

    private func sliderRow(title: String, valueText: String, content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(.white)
                Spacer()
                Text(valueText).font(.subheadline).foregroundStyle(.secondary)
            }
            content()
        }
        .padding(.vertical, 6)
    }

    private func speedLabel(_ s: Double) -> String {
        if s == 1 { return "1x" }
        var text = String(format: "%.2fx", s)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }
}

struct SettingsSectionCard<Content: View>: View {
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

private struct ProfileEditorView: View {
    @EnvironmentObject var store: AppStore
    @State private var usernameText: String = ""
    @State private var avatarItem: PhotosPickerItem?
    @State private var bannerItem: PhotosPickerItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                ZStack {
                    Circle().fill(Color(0xFF3A3A3E))
                    if let avatar = store.settings.avatarFile,
                       let image = UIImage(contentsOfFile: store.assetsDir.appendingPathComponent(avatar).path) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Image(systemName: "photo").foregroundStyle(.white.opacity(0.8))
                    }
                }
                .frame(width: 72, height: 72)
                .clipShape(Circle())
                Text("Tap the picture tools below to change your avatar and banner.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            TextField("Username", text: $usernameText)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            HStack(spacing: 10) {
                Button("Save username") {
                    let name = usernameText.trimmingCharacters(in: .whitespaces)
                    if (3...20).contains(name.count) {
                        store.settings.username = name
                        store.saveSettings()
                        store.showToast("Username saved")
                    } else {
                        store.showToast("Use 3–20 characters")
                    }
                }
                .buttonStyle(.bordered).tint(.white)
                PhotosPicker(selection: $avatarItem, matching: .images) {
                    Text("Avatar")
                }
                .buttonStyle(.bordered).tint(.white)
                PhotosPicker(selection: $bannerItem, matching: .any(of: [.images, .videos])) {
                    Text("Banner: \(store.settings.bannerKind.lowercased())")
                }
                .buttonStyle(.bordered).tint(.white)
            }
            if let banner = store.settings.bannerFile {
                if store.settings.bannerKind == "VIDEO" {
                    Label(banner, systemImage: "play.rectangle")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                } else if let image = UIImage(contentsOfFile: store.assetsDir.appendingPathComponent(banner).path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 110)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                }
                Button("Remove banner", role: .destructive) {
                    store.settings.bannerFile = nil
                    store.settings.bannerKind = "NONE"
                    store.saveSettings()
                }
                .font(.subheadline.weight(.semibold))
            }
        }
        .onAppear { usernameText = store.settings.username }
        .onChange(of: avatarItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let name = PhotoPickerItemCopy.saveImageData(data, to: store.assetsDir, prefix: "avatar") {
                    store.settings.avatarFile = name
                    store.saveSettings()
                }
            }
        }
        .onChange(of: bannerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                let isVideo = newItem.supportedContentTypes.contains(where: { $0.conforms(to: .movie) })
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    let name = PhotoPickerItemCopy.saveImageData(data, to: store.assetsDir, prefix: isVideo ? "banner-video" : "banner")
                    if let name {
                        store.settings.bannerFile = name
                        store.settings.bannerKind = isVideo ? "VIDEO" : (data.starts(with: [0x47, 0x49, 0x46]) ? "GIF" : "PHOTO")
                        store.saveSettings()
                    }
                }
            }
        }
    }
}

private struct BackupControlsView: View {
    @EnvironmentObject var store: AppStore
    @Binding var shareItem: ShareItem?
    @State private var showImporter = false
    @State private var exporting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Backup").font(.body.weight(.semibold)).foregroundStyle(.white)
            Text("Everything: songs, covers, videos, lyrics, playlists, profile, banner, background, stats.")
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button(exporting ? "Exporting…" : "Export .six") { export(asSix: true) }
                    .buttonStyle(.bordered).tint(.white).disabled(exporting)
                Button(exporting ? "Exporting…" : "Export .zip") { export(asSix: false) }
                    .buttonStyle(.bordered).tint(.white).disabled(exporting)
            }
            Button("Import backup") { showImporter = true }
                .buttonStyle(.bordered).tint(.white)
        }
        .padding(.bottom, 10)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.zip, .data]) { result in
            if case .success(let url) = result {
                importBackup(from: url)
            }
        }
    }

    private func export(asSix: Bool) {
        exporting = true
        Task {
            do {
                let url = try ExportImport.exportBackup(store: store, asSix: asSix)
                shareItem = ShareItem(url: url)
            } catch {
                store.showToast(error.localizedDescription)
            }
            exporting = false
        }
    }

    private func importBackup(from url: URL) {
        Task {
            do {
                let count = try ExportImport.importBackup(from: url, store: store)
                store.showToast("Imported \(count) songs")
            } catch {
                store.showToast(error.localizedDescription)
            }
        }
    }
}

private struct DeveloperGateView: View {
    @EnvironmentObject var store: AppStore
    @State private var code: String = ""
    @State private var showUnlockedAlert = false

    private let expectedCode = "bY7TG76HB78G7856tb7Y56rtY8N786T5b6t5rVY80g5Ry8n78G6hUh6T"

    var body: some View {
        SettingsSectionCard(title: "Developer Panel") {
            Text("Enter your developer code to unlock this panel.")
                .font(.body).foregroundStyle(.secondary)
                .padding(.top, 8)
            TextField("Developer code", text: $code)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(.vertical, 10)
            Button("Unlock Developer Panel") {
                if code.trimmingCharacters(in: .whitespaces) == expectedCode {
                    store.settings.devUnlocked = true
                    store.saveSettings()
                    showUnlockedAlert = true
                } else {
                    store.showToast("Wrong code")
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(.black)
            .padding(.bottom, 10)
        }
        .alert("Congrats, you've unlocked the developer panel.", isPresented: $showUnlockedAlert) {
            Button("Nice", role: .cancel) {}
        }
    }
}
