//
//  LiveRecordingTests.swift
//  SmartBriefTests
//
//  Waveform levels, live text, the Live Activity's content, and stopping from the Lock Screen.
//

import AVFoundation
import Foundation
import AtlasDesign
import SwiftData
import Testing
@testable import SmartBrief

@MainActor
struct LiveRecordingTests {
    private let environment: ImportTestEnvironment
    private let vietnamese = Locale(identifier: "vi")

    init() throws {
        environment = try ImportTestEnvironment()
    }

    private var capture: FakeAudioCapture { environment.capture }

    @Test func levelFollowsTheVoice() {
        let loudness = SoundLevel()
        #expect(loudness.current == 0)
        loudness.append(ToneBuffer.make(seconds: 0.1))
        #expect(loudness.current > 0.9)
        loudness.append(silence(seconds: 0.1))
        #expect(loudness.current == 0)
    }

    @Test func windowConvertsTo16kAndKeepsThirtySeconds() {
        let window = SpeechWindow()
        for _ in 0..<20 { window.append(ToneBuffer.make(seconds: 0.1, channels: 2)) }
        #expect(abs(window.samples.count - 32_000) < 1_600)
        for _ in 0..<40 { window.append(ToneBuffer.make(seconds: 1)) }
        #expect(window.samples.count == 480_000)
        window.removeFirst(1_000_000)
        #expect(window.samples.isEmpty)
    }

    @Test func detachingAnOldWindowKeepsTheNewOne() {
        let audio = LiveAudio(), old = SpeechWindow(), new = SpeechWindow()
        audio.attach(old)
        audio.attach(new)
        audio.detach(old)
        audio.append(ToneBuffer.make(seconds: 1))
        #expect(old.samples.isEmpty)
        #expect(!new.samples.isEmpty)
    }

    @Test func findsSpeechAndPauses() {
        let voice = [Float](repeating: 0.2, count: 16_000), quiet = [Float](repeating: 0.001, count: 16_000)
        #expect(!SpeechActivity([]).hasSpeech)
        #expect(!SpeechActivity(quiet).hasSpeech)
        #expect(SpeechActivity(voice).hasSpeech)
        #expect(!SpeechActivity(voice).isSentenceOver)
        #expect(SpeechActivity(voice + quiet).isSentenceOver)
        #expect(SpeechActivity(Array(repeating: voice, count: 16).flatMap { $0 }).isSentenceOver)
    }

    @Test func liveTextShowsSpeechAndSettlesAtAPause() async throws {
        let audio = LiveAudio()
        let live = LiveTranscript(audio: audio, transcriber: ScriptedSpeechTranscriber.sample, pause: .milliseconds(20))
        let run = Task { await live.run(locale: vietnamese) }
        try await environment.waitUntil {
            audio.append(ToneBuffer.make(seconds: 0.1))
            return live.current == "Xin chào."
        }
        audio.append(silence(seconds: 1))
        try await environment.waitUntil { live.settled == ["Xin chào."] }
        #expect(live.current.isEmpty)
        run.cancel()
        await run.value
    }

    @Test func liveTextIgnoresSilence() async throws {
        let audio = LiveAudio()
        let live = LiveTranscript(audio: audio, transcriber: ScriptedSpeechTranscriber.sample, pause: .milliseconds(5))
        let run = Task { await live.run(locale: vietnamese) }
        for _ in 0..<30 {
            audio.append(silence(seconds: 0.5))
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(live.current.isEmpty && live.settled.isEmpty)
        run.cancel()
        await run.value
    }

    @Test func liveTextNeverDownloadsTheModel() async {
        var transcriber = ScriptedSpeechTranscriber.sample
        transcriber.modelAvailability = .needsDownload
        // Returns at once instead of running until cancelled.
        await LiveTranscript(audio: LiveAudio(), transcriber: transcriber).run(locale: vietnamese)
    }

    @Test func liveActivityContent() {
        let now = Date(timeIntervalSince1970: 1_000)
        func phase(_ state: RecordingState) -> RecordingActivityAttributes.Phase? {
            RecordingActivity.content(for: state, elapsed: 90, now: now)?.phase
        }
        #expect(phase(.idle) == nil)
        #expect(phase(.starting) == nil)
        #expect(phase(.recording) == .recording)
        #expect(phase(.interrupted) == .paused)
        #expect(phase(.saving) == .saving)
        #expect(phase(.failed(.storageFull)) == .stopped)
        #expect(phase(.failed(.microphoneDenied)) == nil)
        let content = RecordingActivity.content(for: .recording, elapsed: 90, now: now)
        #expect(content?.clockStart == Date(timeIntervalSince1970: 910))
        #expect(content?.clockEnd == Date(timeIntervalSince1970: 1_060))
    }

    @Test func stoppingWhileLockedSavesNowAndTranscribesLater() async throws {
        let coordinator = AppCoordinator(dependencies: environment.dependencies())
        await coordinator.startRecording().value
        capture.speak(seconds: 6)
        coordinator.didEnterBackground()
        #expect(coordinator.recorder.state == .recording)

        // What StopRecordingIntent calls. The intent itself is shared, so parallel tests would stop each other.
        await coordinator.stopRecording().value

        let brief = try #require(try environment.briefs().first)
        #expect(abs(brief.duration - 6) < 0.05)
        #expect(brief.status != .ready)
        #expect(coordinator.presentation == nil)
        #expect(!coordinator.importJob.isRunning)

        await coordinator.didBecomeActive()?.value
        try await environment.waitUntil { !coordinator.importJob.isRunning }
        #expect(brief.status == .ready)
        #expect(coordinator.path == [.transcript(brief.id)])
        #expect(coordinator.didBecomeActive() == nil, "Runs once")
    }

    private func silence(seconds: Double) -> AVAudioPCMBuffer {
        let buffer = ToneBuffer.make(seconds: seconds)
        for frame in 0..<Int(buffer.frameLength) { buffer.floatChannelData![0][frame] = 0 }
        return buffer
    }
}
