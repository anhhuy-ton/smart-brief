//
//  NowPlaying.swift
//  SmartBrief
//
//  Shows the audio on the Lock Screen and in Control Center, and passes on
//  what is tapped there or on headphones.
//

import Foundation
import MediaPlayer

@MainActor
final class NowPlaying {
    enum Command: Sendable {
        case play, pause, toggle
        case skip(TimeInterval)
        case seek(TimeInterval)
    }

    nonisolated static let skipInterval: TimeInterval = 15

    private var targets: [(command: MPRemoteCommand, target: Any)] = []

    /// Replaces whatever was shown before. `isPlaying` lets the system move the time on by itself.
    func show(title: String, time: TimeInterval, duration: TimeInterval, isPlaying: Bool) {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: time,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
    }

    func listen(_ onCommand: @escaping @MainActor @Sendable (Command) -> Void) {
        guard targets.isEmpty else { return }
        let center = MPRemoteCommandCenter.shared()
        center.skipBackwardCommand.preferredIntervals = [NSNumber(value: Self.skipInterval)]
        center.skipForwardCommand.preferredIntervals = [NSNumber(value: Self.skipInterval)]
        add(center.playCommand, onCommand) { _ in .play }
        add(center.pauseCommand, onCommand) { _ in .pause }
        add(center.togglePlayPauseCommand, onCommand) { _ in .toggle }
        add(center.skipBackwardCommand, onCommand) { _ in .skip(-NowPlaying.skipInterval) }
        add(center.skipForwardCommand, onCommand) { _ in .skip(NowPlaying.skipInterval) }
        add(center.changePlaybackPositionCommand, onCommand) {
            ($0 as? MPChangePlaybackPositionCommandEvent).map { .seek($0.positionTime) }
        }
    }

    func clear() {
        targets.forEach { $0.command.removeTarget($0.target) }
        targets = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func add(
        _ remote: MPRemoteCommand,
        _ onCommand: @escaping @MainActor @Sendable (Command) -> Void,
        read: @escaping @Sendable (MPRemoteCommandEvent) -> Command?
    ) {
        // The system does not promise to call this on the main thread.
        let target = remote.addTarget { @Sendable event in
            guard let command = read(event) else { return .commandFailed }
            Task { @MainActor in onCommand(command) }
            return .success
        }
        targets.append((remote, target))
    }
}
