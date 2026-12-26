//
//  RecordingControllerTests.swift
//  SmartBriefTests
//

import Foundation
import AtlasDesign
import os
import SwiftData
import Testing
@testable import SmartBrief

@MainActor
struct RecordingControllerTests {
    private let environment: ImportTestEnvironment
    private let vietnamese = Locale(identifier: "vi")

    init() throws {
        environment = try ImportTestEnvironment()
    }

    private var capture: FakeAudioCapture { environment.capture }

    @Test func recordsAndSavesABrief() async throws {
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        #expect(recorder.state == .recording)
        capture.speak(seconds: 7)
        recorder.refresh()
        #expect(abs(recorder.elapsed - 7) < 0.05)

        let brief = try #require(await recorder.finish())

        #expect(brief.source == .recording)
        #expect(brief.locale.identifier == "vi")
        #expect(abs(brief.duration - 7) < 0.05)
        let audio = try #require(brief.audioURL(in: environment.extractor.audioDirectory))
        #expect(FileManager.default.fileExists(atPath: audio.path()))
        #expect(environment.recordings.parts(of: brief.id).isEmpty)
        #expect(recorder.state == .idle)
        #expect(!capture.isRunning)
    }

    @Test func aRecordingLeftBehindIsFoundAndSaved() async throws {
        await environment.recorder().start(locale: vietnamese)
        capture.speak(seconds: 11)

        // A new controller, as after the app was closed.
        let relaunched = environment.recorder()
        await relaunched.loadUnfinished()
        let left = try #require(relaunched.unfinished.first)
        #expect(left.duration >= 9.9)

        let brief = try #require(await relaunched.save(left))
        #expect(brief.duration >= 9.9)
        #expect(brief.locale.identifier == "vi")
        #expect(relaunched.unfinished.isEmpty)
    }

    @Test func aRecordingLeftBehindCanGoOn() async throws {
        await environment.recorder().start(locale: vietnamese)
        capture.speak(seconds: 10)

        let relaunched = environment.recorder()
        await relaunched.loadUnfinished()
        let left = try #require(relaunched.unfinished.first)
        await relaunched.start(locale: Locale(identifier: "en"), continuing: left)
        #expect(relaunched.unfinished.isEmpty)
        capture.speak(seconds: 5)

        let brief = try #require(await relaunched.finish())
        #expect(brief.id == left.id)
        #expect(abs(brief.duration - 15) < 0.1)
        #expect(brief.locale.identifier == "vi", "Keeps the language it started with")
    }

    @Test func savingTheSameRecordingTwiceKeepsOneBrief() async throws {
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        capture.speak(seconds: 5)
        let session = try #require(recorder.session)
        let first = try #require(await recorder.finish())

        // As if the app closed after saving the Brief but before deleting the parts.
        try environment.recordings.save(session)
        let second = await recorder.save(UnfinishedRecording(session: session, duration: 5))

        #expect(second === first)
        #expect(try environment.briefs().count == 1)
    }

    @Test func anInterruptionPausesAndResumes() async throws {
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        capture.speak(seconds: 3)
        capture.send(.interrupted)
        #expect(recorder.state == .interrupted)
        #expect(abs(recorder.elapsed - 3) < 0.05)

        capture.resumeError = RecordingFailure.microphoneUnavailable
        recorder.resume()
        #expect(recorder.state == .interrupted)

        capture.resumeError = nil
        recorder.resume()
        #expect(recorder.state == .recording)
        capture.speak(seconds: 2)
        #expect(abs(try #require(await recorder.finish()).duration - 5) < 0.05)
    }

    @Test func canBeSavedWhileInterrupted() async throws {
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        capture.speak(seconds: 3)
        capture.send(.interrupted)
        #expect(await recorder.finish() != nil)
    }

    @Test func withoutPermissionNothingIsRecorded() async {
        capture.isPermitted = false
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        #expect(recorder.state == .failed(.microphoneDenied))
        await recorder.closeFailure()
        #expect(recorder.state == .idle)
        #expect(recorder.unfinished.isEmpty)
    }

    @Test func aMicrophoneThatCannotStartLeavesNoFolder() async {
        capture.startError = RecordingFailure.microphoneUnavailable
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        #expect(recorder.state == .failed(.microphoneUnavailable))
        let folders = (try? FileManager.default.contentsOfDirectory(atPath: environment.recordings.directory.path())) ?? []
        #expect(folders.isEmpty)
    }

    @Test func doesNotStartWithoutFreeSpace() async {
        let recorder = environment.recorder { 1_000 }
        await recorder.start(locale: vietnamese)
        #expect(recorder.state == .failed(.notEnoughSpace))
        #expect(!capture.isRunning)
    }

    @Test func stopsBeforeStorageIsFullAndKeepsTheAudio() async throws {
        let free = OSAllocatedUnfairLock<Int64>(initialState: 10_000_000_000)
        let recorder = environment.recorder { free.withLock { $0 } }
        await recorder.start(locale: vietnamese)
        capture.speak(seconds: 6)

        free.withLock { $0 = 300_000_000 }
        recorder.refresh()
        #expect(recorder.isSpaceLow)
        #expect(recorder.state == .recording)

        free.withLock { $0 = 100_000_000 }
        recorder.refresh()
        #expect(recorder.state == .failed(.storageFull))
        #expect(!capture.isRunning)
        #expect(abs(try #require(await recorder.finish()).duration - 6) < 0.05)
    }

    @Test func aFailedSaveKeepsTheRecording() async throws {
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        capture.speak(seconds: 6)
        // A file where the audio folder should be makes joining fail.
        try Data().write(to: environment.extractor.audioDirectory)

        #expect(await recorder.finish() == nil)
        #expect(recorder.state == .failed(.saveFailed))

        try FileManager.default.removeItem(at: environment.extractor.audioDirectory)
        #expect(await recorder.finish() != nil)
    }

    @Test func stoppingWithoutAudioLeavesNothingBehind() async throws {
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        #expect(await recorder.finish() == nil)
        #expect(recorder.state == .idle)
        #expect(try environment.briefs().isEmpty)
    }

    @Test func theLanguageCanChangeWhileRecording() async throws {
        let recorder = environment.recorder()
        await recorder.start(locale: vietnamese)
        capture.speak(seconds: 5)
        recorder.setLocale(Locale(identifier: "en"))
        #expect(await environment.recordings.unfinished().first?.session.localeIdentifier == "en")
        #expect(try #require(await recorder.finish()).locale.identifier == "en")
    }

    @Test func discardDeletesTheAudio() async throws {
        await environment.recorder().start(locale: vietnamese)
        capture.speak(seconds: 6)
        let relaunched = environment.recorder()
        await relaunched.loadUnfinished()
        relaunched.discard(try #require(relaunched.unfinished.first))
        #expect(relaunched.unfinished.isEmpty)
        #expect(await environment.recordings.unfinished().isEmpty)
    }

    @Test func coordinatorGoesFromRecordingToTranscript() async throws {
        let coordinator = AppCoordinator(dependencies: environment.dependencies())
        await coordinator.startRecording().value
        #expect(coordinator.presentation == .fullScreenCover(.recording))
        capture.speak(seconds: 6)

        await coordinator.stopRecording().value
        #expect(coordinator.presentation == nil)
        try await environment.waitUntil { !coordinator.importJob.isRunning }

        let brief = try #require(try environment.briefs().first)
        #expect(brief.status == .ready)
        #expect(coordinator.path == [.transcript(brief.id)])
    }

    @Test func importsCutOffByAQuitCanBeTriedAgain() throws {
        let brief = Brief(title: "Cut off", source: .recording, locale: vietnamese)
        brief.status = .transcribing
        environment.context.insert(brief)
        try environment.context.save()
        try environment.dependencies().importService.failInterruptedImports()
        #expect(brief.status == .failed)
        #expect(brief.failure == .cancelled)
    }
}
