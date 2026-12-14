import Foundation
import AVFoundation
import MediaPlayer
import UIKit

@MainActor
final class AudioPlayer: ObservableObject {
    @Published var isPlaying: Bool = false
    @Published var position: Double = 0
    @Published var duration: Double = 0
    @Published var bufferedAhead: Double = 0
    @Published var currentTrack: Track?
    @Published var queue: [Track] = []
    @Published var queueURLs: [URL] = []
    @Published var queueIndex: Int = 0
    @Published var speed: Float = 1.0
    @Published var loopMode: String = "OFF"
    @Published var shuffleEnabled: Bool = false
    @Published var sleepRemainingSec: Int = 0

    let player = AVPlayer()
    var onTrackStarted: ((Track) -> Void)?
    var onSecondPlayed: (() -> Void)?

    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var secondTickAccum: Double = 0
    private var lastSecondStamp: Double = 0

    init() {
        setupAudioSession()
        setupRemoteCommands()
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let current = self.player.currentTime().seconds
                if current.isFinite { self.position = max(0, current) }
                if let item = self.player.currentItem {
                    let dur = item.duration.seconds
                    if dur.isFinite && dur > 0 { self.duration = dur }
                    if let range = item.loadedTimeRanges.last?.timeRangeValue {
                        let end = range.start.seconds + range.duration.seconds
                        self.bufferedAhead = max(0, end - self.position)
                    }
                }
                self.isPlaying = self.player.rate != 0
                if self.isPlaying {
                    if self.lastSecondStamp > 0 {
                        self.secondTickAccum += max(0, current - self.lastSecondStamp)
                        if self.secondTickAccum >= 1 {
                            self.secondTickAccum = 0
                            self.onSecondPlayed?()
                            if self.sleepRemainingSec > 0 {
                                self.sleepRemainingSec -= 1
                                if self.sleepRemainingSec == 0 { self.player.pause() }
                            }
                        }
                    }
                }
                self.lastSecondStamp = current
                self.applyDevSpeedIllusions()
                self.updateNowPlaying()
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleItemEnded() }
        }
    }

    private func setupAudioSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: event.positionTime) }
            return .success
        }
    }

    private func handleItemEnded() {
        if loopMode == "ONE" {
            player.seek(to: .zero)
            player.play()
            return
        }
        if queueIndex + 1 < queue.count {
            playAt(index: queueIndex + 1)
        } else if loopMode == "ALL" && !queue.isEmpty {
            playAt(index: 0)
        } else {
            isPlaying = false
            player.pause()
            player.seek(to: .zero)
        }
    }

    func playQueue(tracks: [Track], urls: [URL], startIndex: Int) {
        queue = tracks
        queueURLs = urls
        playAt(index: startIndex)
    }

    func playAt(index: Int) {
        guard queue.indices.contains(index), queueURLs.indices.contains(index) else { return }
        queueIndex = index
        let track = queue[index]
        currentTrack = track
        player.replaceCurrentItem(with: AVPlayerItem(url: queueURLs[index]))
        player.rate = speed
        player.play()
        isPlaying = true
        duration = track.duration > 0 ? track.duration : 0
        position = 0
        onTrackStarted?(track)
        updateNowPlaying()
    }

    func toggle() {
        if player.rate != 0 {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
        updateNowPlaying()
    }

    func pause() {
        player.pause()
        isPlaying = false
        updateNowPlaying()
    }

    func next() {
        if queueIndex + 1 < queue.count {
            playAt(index: queueIndex + 1)
        } else if loopMode == "ALL" && !queue.isEmpty {
            playAt(index: 0)
        }
    }

    func previous() {
        if position > 3 {
            seek(to: 0)
        } else if queueIndex > 0 {
            playAt(index: queueIndex - 1)
        }
    }

    func seek(to seconds: Double) {
        player.seek(to: CMTime(seconds: max(0, seconds), preferredTimescale: 600))
        position = max(0, seconds)
        updateNowPlaying()
    }

    func seekFraction(_ fraction: Double) {
        seek(to: duration * fraction.coerce(in: 0...1))
    }

    func setSpeed(_ value: Float) {
        speed = value
        if player.rate != 0 { player.rate = value }
    }

    func cycleSpeed() -> Float {
        let steps: [Float] = [1.0, 1.25, 1.5, 2.0, 0.75]
        let current = steps.firstIndex(of: speed) ?? 0
        let next = steps[(current + 1) % steps.count]
        setSpeed(next)
        return next
    }

    func applyLoop(_ mode: String) {
        loopMode = mode
    }

    func cycleLoop() -> String {
        let next = loopMode == "OFF" ? "ALL" : (loopMode == "ALL" ? "ONE" : "OFF")
        loopMode = next
        return next
    }

    func setShuffle(_ enabled: Bool) {
        shuffleEnabled = enabled
        // Store.playShuffled already shuffles the queue before handing it over.
    }

    func removeAt(_ index: Int) {
        guard queue.indices.contains(index) else { return }
        queue.remove(at: index)
        if queueURLs.indices.contains(index) { queueURLs.remove(at: index) }
        if index < queueIndex { queueIndex -= 1 }
        if index == queueIndex && !queue.isEmpty {
            playAt(index: min(queueIndex, queue.count - 1))
        }
    }

    func move(from: Int, to: Int) {
        guard queue.indices.contains(from), queue.indices.contains(to), from != to else { return }
        let track = queue.remove(at: from)
        queue.insert(track, at: to)
        if queueURLs.indices.contains(from) {
            let url = queueURLs.remove(at: from)
            queueURLs.insert(url, at: min(to, queueURLs.count))
        }
        if from == queueIndex { queueIndex = to }
        else if from < queueIndex && to >= queueIndex { queueIndex -= 1 }
        else if from > queueIndex && to <= queueIndex { queueIndex += 1 }
    }

    func playNext(_ track: Track, url: URL) {
        let at = min(queueIndex + 1, queue.count)
        queue.insert(track, at: at)
        queueURLs.insert(url, at: min(at, queueURLs.count))
    }

    func setSleepTimer(minutes: Int) {
        sleepRemainingSec = minutes * 60
    }

    private func applyDevSpeedIllusions() {
        let dev = DevState.shared
        guard dev.tapeDeterioration || dev.chaos || dev.shepard else { return }
        var factor: Float = 1
        if dev.tapeDeterioration {
            let plays = Float(currentTrack?.playCount ?? 0)
            let deterioration = min(1, plays / 25)
            factor *= 1 + 0.02 * sin(Float(position) * 2.2) * deterioration
        }
        if dev.chaos {
            let phase = Int(position / 3) % 7
            if phase == 3 { factor *= 0.88 }
            else if phase == 5 { factor *= 1.06 }
        }
        if dev.shepard {
            let ramp = Float(Int(position) % 12) / 12
            factor *= 1 + ramp * 0.18
        }
        let target = min(max(speed * factor, 0.25), 3)
        if abs(target - player.rate) > 0.004 && player.rate != 0 {
            player.rate = target
        }
    }

    func updateNowPlaying() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(player.rate == 0 ? speed : player.rate) : 0.0,
        ]
        if let coverName = track.coverFileName {
            let coverURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("covers").appendingPathComponent(coverName)
            if let image = UIImage(contentsOfFile: coverURL.path) {
                info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

private extension Double {
    func coerce(in range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
