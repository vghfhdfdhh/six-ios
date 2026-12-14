# Six for iOS

The iPhone version of Six: save TikTok audio (share sheet + paste link), offline library, synced lyrics, playlists/albums, listening stats, tabbed Settings, Developer Panel, widget, and share-extension quick save.

Copyright (c) presssix.

## Get an IPA without a Mac (free path)

1. Create a free account on github.com.
2. Create a new **public** repository (e.g. `six-ios`).
3. Upload the *contents* of this `SixiOS` folder to the repo root (including `.github/`).
4. Open the repo's **Actions** tab — the “Build Six IPA” workflow runs on a cloud Mac, generates the Xcode project, builds unsigned, and produces `SixiOS.ipa` as a downloadable artifact.
5. Install the IPA on your iPhone with a free signing tool on Windows (Sideloadly/AltStore) using your Apple ID. Free signing lasts 7 days per install.
6. For TestFlight/App Store release you need a paid Apple Developer account ($99/year) and a signed build.

## Build locally (needs a Mac)

1. Install Xcode 15+ and XcodeGen (`brew install xcodegen`).
2. Run `xcodegen generate --spec project.yml`.
3. Open `SixiOS.xcodeproj`, pick your team, run on your iPhone.

## What's inside

- **App** (`Sources/App`): SwiftUI player (AVPlayer with background audio, lock-screen/media controls), TikTok link resolver + downloader, audio extraction for shared videos, offline library with A–Z/sort/playlists/albums/edit/re-download, synced lyrics cached as `.lrc` sidecars, Up Next queue, 8 player styles, album-art gestures, listening stats, shareable stats photo, `.six`/`.zip` export-import, tabbed Settings (Customization, Audio, Downloads, Profile, Data, Developer).
- **Share extension** (`Sources/ShareExtension`): “Save to Six” in any app's share sheet — links and videos land in the app-group inbox and import on next open.
- **Widget** (`Sources/Widget`): Six Player home-screen widget (cover, title, prev/play/next via `sixios://` actions the app handles).
- **Developer Panel** (Settings → Developer, unlock code in the app): patchbay toggles, bit-crusher/codec/M/S/pan/phase/sub/grain controls stored for the session, tape/chaos/Shepard speed illusions applied live, room-noise toggle, buffer telemetry, file forensics, ASCII mode and wireframe X-Ray overlays.

## Honest limitations

- This project was authored without access to a Mac/Xcode in the build environment, so it has not been compiled here yet — the first GitHub Actions run is the real compile test. Fix any errors the log shows and push again.
- AVPlayer has no PCM-level insert point like the Android build, so iOS bit-crushing/M/S/phase/grain toggles are stored state (speed-based effects are live); FFT/hex/Lissajous meters from Android aren't included.
- The unsigned CI IPA must be signed before it installs (free Apple ID sideloading works for personal testing).
- App Store review may reject TikTok audio-saving features on intellectual-property grounds.
