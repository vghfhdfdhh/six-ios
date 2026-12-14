import SwiftUI
import PhotosUI

private struct TosSectionData: Identifiable {
    var id: Int { title.hashValue }
    var title: String
    var body: String
}

private let tosSections: [TosSectionData] = [
    TosSectionData(title: "Six", body: "Copyright (c) presssix. All rights reserved. Six, its logo and design belong to Six. You may install and use Six on your own devices for your own personal use."),
    TosSectionData(title: "License", body: "Six is licensed to you personally — not sold. You may not copy, redistribute, sell, lease, publish or modify Six, or use its name or logo for another product. Updates may change or remove features, and updated terms will be shown here for your acceptance."),
    TosSectionData(title: "Your library", body: "Songs you save, playlists and albums you make, your profile, and your listening stats are stored on this phone. There is no Six account and no cloud copy — deleting the app data deletes them. Six is not affiliated with TikTok or any artist or label."),
    TosSectionData(title: "Privacy", body: "No ads. No trackers. No account server. Your library, profile and stats stay on this device. A connection is used only when you open a TikTok link, download audio or covers, or fetch lyrics."),
    TosSectionData(title: "Limits", body: "Six is provided as-is, with no warranty that any link can be saved or that playback will be uninterrupted. To the extent allowed by law, Six is not liable for lost data or other indirect damage from using it. Questions and reports: presssix."),
]

struct TosView: View {
    @EnvironmentObject var store: AppStore
    @State private var checked = false
    @State private var declined = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if declined {
                VStack(spacing: 16) {
                    Text("Six can't start without the Terms.")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Button("Go back") { declined = false }
                        .buttonStyle(.bordered)
                        .tint(.white)
                }
                .padding(28)
            } else {
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            VStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 20).fill(Color.black)
                                    Image("SixLogo")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 52, height: 52)
                                }
                                .frame(width: 72, height: 72)
                                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.18), lineWidth: 1))
                                Text("Six")
                                    .font(.system(size: 34, weight: .black))
                                    .foregroundStyle(.white)
                                Text("Terms of Service")
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(.white)
                                Text("Copyright (c) presssix")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 30)

                            ForEach(tosSections) { section in
                                DisclosureGroup {
                                    Text(section.body)
                                        .font(.body)
                                        .foregroundStyle(Color(0xFFC9C9D1))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.top, 10)
                                } label: {
                                    Text(section.title)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.white)
                                }
                                .padding(18)
                                .background(RoundedRectangle(cornerRadius: 22).fill(Color(0xFF141416)))
                                .tint(.white)
                            }
                            Spacer().frame(height: 20)
                        }
                        .padding(.horizontal, 22)
                    }

                    VStack(spacing: 14) {
                        Button {
                            checked.toggle()
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 9)
                                        .fill(checked ? Color.white : Color.clear)
                                    RoundedRectangle(cornerRadius: 9)
                                        .stroke(checked ? Color.white : Color.white.opacity(0.4), lineWidth: 1.5)
                                    if checked {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.black)
                                    }
                                }
                                .frame(width: 28, height: 28)
                                Text("I agree to the Terms of Service")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        HStack(spacing: 12) {
                            Button("Decline") { declined = true }
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
                                .foregroundStyle(.white)

                            Button("I agree") {
                                store.settings.tosAccepted = true
                                store.saveSettings()
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Capsule().fill(checked ? Color.white : Color.white.opacity(0.18)))
                            .foregroundStyle(checked ? .black : .white.opacity(0.5))
                            .disabled(!checked)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 16)
                    .background(Color.black.opacity(0.94))
                }
            }
        }
    }
}

struct SignupView: View {
    @EnvironmentObject var store: AppStore
    @State private var username: String = ""
    @State private var avatarItem: PhotosPickerItem?
    @State private var bannerItem: PhotosPickerItem?
    @State private var avatarName: String?
    @State private var bannerName: String?
    @State private var bannerKind: String = "NONE"

    private var usernameValid: Bool {
        let trimmed = username.trimmingCharacters(in: .whitespaces)
        return (3...20).contains(trimmed.count) && trimmed.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." || $0 == " " }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20).fill(Color.black)
                        Image("SixLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                    }
                    .frame(width: 72, height: 72)
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.18), lineWidth: 1))
                    Text("Make your Six profile")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Text("Just a username — no email, no password, nothing leaves your phone.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 30)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Username").font(.body.weight(.semibold)).foregroundStyle(.white)
                    TextField("e.g. six", text: $username)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Text(username.isEmpty ? "3–20 characters. Letters, numbers, . and _ are fine." : (usernameValid ? "That works." : "Use 3–20 letters, numbers, . or _"))
                        .font(.caption)
                        .foregroundStyle(usernameValid || username.isEmpty ? Color.secondary : Color.red)
                }

                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 8) {
                        PhotosPicker(selection: $avatarItem, matching: .images) {
                            ZStack {
                                Circle().fill(Color(0xFF3A3A3E))
                                if let avatar = store.settings.avatarFile,
                                   let image = UIImage(contentsOfFile: store.assetsDir.appendingPathComponent(avatar).path) {
                                    Image(uiImage: image).resizable().scaledToFill()
                                } else if let name = avatarName,
                                          let image = UIImage(contentsOfFile: store.assetsDir.appendingPathComponent(name).path) {
                                    Image(uiImage: image).resizable().scaledToFill()
                                } else {
                                    Image(systemName: "photo").font(.title2).foregroundStyle(.white.opacity(0.7))
                                }
                            }
                            .frame(width: 104, height: 104)
                            .clipShape(Circle())
                        }
                        Text("Profile picture").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        Text(avatarName ?? "Photo or GIF").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 8) {
                        PhotosPicker(selection: $bannerItem, matching: .any(of: [.images, .videos])) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 24).fill(Color(0xFF232327))
                                if bannerKind == "VIDEO" {
                                    VStack(spacing: 6) {
                                        Image(systemName: "play.rectangle.fill").font(.title).foregroundStyle(.white)
                                        Text(bannerName ?? "Video banner").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                } else if let name = bannerName,
                                          let image = UIImage(contentsOfFile: store.assetsDir.appendingPathComponent(name).path) {
                                    Image(uiImage: image).resizable().scaledToFill()
                                } else {
                                    VStack(spacing: 6) {
                                        Image(systemName: "photo").font(.title2).foregroundStyle(.white.opacity(0.7))
                                        Text("Photo, GIF or video").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .frame(height: 104)
                            .clipShape(RoundedRectangle(cornerRadius: 24))
                        }
                        Text("Banner").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        Text(bannerKind == "NONE" ? "Optional" : bannerKind.lowercased().capitalized)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }

                Button {
                    store.settings.username = username.trimmingCharacters(in: .whitespaces)
                    if store.settings.userIDNumber.isEmpty {
                        store.settings.userIDNumber = String(Int.random(in: 1_000_000_000...9_999_999_999))
                    }
                    if store.settings.joinedAt == 0 {
                        store.settings.joinedAt = Date().timeIntervalSince1970
                    }
                    if let avatarName { store.settings.avatarFile = avatarName }
                    if let bannerName {
                        store.settings.bannerFile = bannerName
                        store.settings.bannerKind = bannerKind
                    }
                    store.settings.onboarded = true
                    store.saveSettings()
                } label: {
                    Text("Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .buttonStyle(.borderedProminent)
                .tint(usernameValid ? .white : .gray)
                .foregroundStyle(.black)
                .disabled(!usernameValid)

                Text("Profile stays on this device. You can change everything later in Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, 30)
            }
            .padding(.horizontal, 24)
        }
        .background(Color.black)
        .onChange(of: avatarItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let name = PhotoPickerItemCopy.saveImageData(data, to: store.assetsDir, prefix: "avatar") {
                    avatarName = name
                }
            }
        }
        .onChange(of: bannerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                let isVideo = newItem.supportedContentTypes.contains(where: { $0.conforms(to: .movie) })
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let name = PhotoPickerItemCopy.saveImageData(data, to: store.assetsDir, prefix: isVideo ? "banner-video" : "banner") {
                    bannerName = name
                    bannerKind = isVideo ? "VIDEO" : (data.starts(with: [0x47, 0x49, 0x46]) ? "GIF" : "PHOTO")
                }
            }
        }
    }
}
