//
//  AudioPlayer.swift
//  SmartBrief
//
//  Plays the saved audio of one Brief at a time.
//

import AVFAudio
import Combine
import Foundation

@MainActor
final class AudioPlayer: ObservableObject {
    /// Nil until audio is loaded.
    @Published private(set) var availability: AudioAvailability?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0

    private let audioDirectory: URL
    private let nowPlaying = NowPlaying()
    private var title = ""
    private var player: AVAudioPlayer?
    private var isShownOutside = false
    private var ticker: Task<Void, Never>?
    private var routeObserver: AnyCancellable?

    init(audioDirectory: URL) {
        self.audioDirectory = audioDirectory
        routeObserver = NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
            .compactMap { $0.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt }
            .filter { $0 == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue }
            .receive(on: DispatchQueue.main)
            // Unplugged headphones must not play a lecture out loud.
            .sink { [weak self] _ in self?.pause() }
    }

    /// Gets a file ready at `time` without playing it. Nil means the audio was deleted.
    func load(_ fileName: String?, title: String, at time: TimeInterval = 0) {
        stop()
        guard let fileName else {
            availability = .deleted
            return
        }
        guard let player = try? AVAudioPlayer(contentsOf: audioDirectory.appending(path: fileName)) else {
            availability = .unreadable
            return
        }
        self.player = player
        self.title = title
        duration = player.duration
        availability = .ready
        seek(to: time)
    }

    func play() {
        guard let player else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        if currentTime >= duration { seek(to: 0) }
        isPlaying = player.play()
        nowPlaying.listen { [weak self] in self?.handle($0) }
        showNowPlaying()
        startTicker()
    }

    func play(from time: TimeInterval) {
        seek(to: time)
        play()
    }

    func pause() {
        player?.pause()
        refresh()
    }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        let time = min(max(time, 0), duration)
        player.currentTime = time
        currentTime = time
        showNowPlaying()
    }

    func skip(_ seconds: TimeInterval) {
        seek(to: currentTime + seconds)
    }

    /// Lets go of the audio. Does nothing when none is loaded, so it never disturbs a running recording.
    func stop() {
        availability = nil
        guard let player else { return }
        ticker?.cancel()
        player.stop()
        self.player = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        nowPlaying.clear()
        isShownOutside = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, let self, isPlaying else { return }
                refresh()
            }
        }
    }

    /// The system also pauses the audio, for example for a phone call.
    private func refresh() {
        guard let player else { return }
        if isPlaying, !player.isPlaying, player.currentTime == 0 {
            // AVAudioPlayer goes back to the start when it reaches the end.
            currentTime = duration
        } else {
            currentTime = player.currentTime
        }
        guard isPlaying != player.isPlaying else { return }
        isPlaying = player.isPlaying
        showNowPlaying()
    }

    private func handle(_ command: NowPlaying.Command) {
        switch command {
        case .play: play()
        case .pause: pause()
        case .toggle: isPlaying ? pause() : play()
        case .skip(let seconds): skip(seconds)
        case .seek(let time): seek(to: time)
        }
    }

    /// Nothing is shown outside the app until the audio has been played once.
    private func showNowPlaying() {
        isShownOutside = isShownOutside || isPlaying
        guard isShownOutside else { return }
        nowPlaying.show(title: title, time: currentTime, duration: duration, isPlaying: isPlaying)
    }
}
