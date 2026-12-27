//
//  AudioPlayerTests.swift
//  SmartBriefTests
//

import Foundation
import MediaPlayer
import Testing
@testable import SmartBrief

private final class AudioPlayerTestBundleToken {}

/// One at a time: the Lock Screen shows a single audio.
@MainActor
@Suite(.serialized)
struct AudioPlayerTests {
    private let player: AudioPlayer
    private let clip = "clip-en-1min.m4a"

    init() throws {
        let url = try #require(Bundle(for: AudioPlayerTestBundleToken.self).url(forResource: "clip-en-1min", withExtension: "m4a"))
        player = AudioPlayer(audioDirectory: url.deletingLastPathComponent())
    }

    @Test func loadsAtTheAskedTimeWithoutPlaying() {
        player.load(clip, title: "Clip", at: 7)
        #expect(player.availability == .ready)
        #expect(player.currentTime == 7)
        #expect(player.duration > 10)
        #expect(!player.isPlaying)
    }

    @Test func tellsDeletedAudioFromAMissingFile() {
        player.load(nil, title: "Clip")
        #expect(player.availability == .deleted)
        player.load("gone.m4a", title: "Clip")
        #expect(player.availability == .unreadable)
        player.play()
        #expect(!player.isPlaying)
    }

    @Test func staysInsideTheAudio() {
        player.load(clip, title: "Clip")
        player.skip(-5)
        #expect(player.currentTime == 0)
        player.skip(5)
        #expect(player.currentTime == 5)
        player.seek(to: 10_000)
        #expect(player.currentTime == player.duration)
    }

    @Test func playsAndPauses() async throws {
        player.load(clip, title: "Clip")
        player.play(from: 3)
        #expect(player.isPlaying)
        try await waitUntil { player.currentTime > 3.2 }
        player.pause()
        #expect(!player.isPlaying)
        #expect(player.currentTime < 8)
        player.stop()
    }

    @Test func stopsAtTheEndAndPlaysAgainFromTheStart() async throws {
        player.load(clip, title: "Clip")
        player.play(from: player.duration - 0.4)
        try await waitUntil { !player.isPlaying }
        #expect(player.currentTime == player.duration)
        player.play()
        #expect(player.isPlaying)
        #expect(player.currentTime < 1)
        player.stop()
    }

    @Test func stopLetsGoOfTheAudio() {
        player.load(clip, title: "Clip", at: 5)
        player.play()
        player.stop()
        #expect(player.availability == nil)
        #expect(!player.isPlaying)
        #expect(player.currentTime == 0)
    }

    @Test func lockScreenFollowsThePlayer() throws {
        let center = MPNowPlayingInfoCenter.default()
        player.load(clip, title: "Clip")
        #expect(center.nowPlayingInfo == nil)

        player.play(from: 3)
        #expect(center.nowPlayingInfo?[MPMediaItemPropertyTitle] as? String == "Clip")
        #expect(center.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] as? Double == 1)

        player.pause()
        player.seek(to: 6)
        #expect(center.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] as? Double == 0)
        #expect(center.nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? Double == 6)

        player.stop()
        #expect(center.nowPlayingInfo == nil)
    }

    @Test func findsTheLineBeingHeard() {
        #expect(TranscriptList.line(at: 4.9, in: [0, 5, 9]) == 0)
        #expect(TranscriptList.line(at: 5, in: [0, 5, 9]) == 1)
        #expect(TranscriptList.line(at: 60, in: [0, 5, 9]) == 2)
        #expect(TranscriptList.line(at: 1, in: [2, 5]) == nil)
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(30)
        while !condition() {
            try #require(ContinuousClock.now < deadline, "Timed out")
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}
