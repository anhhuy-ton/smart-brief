//
//  ImportJobTests.swift
//  SmartBriefTests
//

import Combine
import Foundation
import SwiftData
import Testing
@testable import SmartBrief

@MainActor
struct ImportJobTests {
    private let environment: ImportTestEnvironment

    init() throws {
        environment = try ImportTestEnvironment()
    }

    private func job(_ transcriber: ScriptedSpeechTranscriber = .sample) -> ImportJob {
        let dependencies = environment.dependencies(transcriber)
        return ImportJob(service: dependencies.importService, transcriber: dependencies.transcriber)
    }

    /// Records every distinct state the job publishes.
    private func record(_ job: ImportJob) -> (states: () -> [ImportState], cancellable: AnyCancellable) {
        var states: [ImportState] = []
        let cancellable = job.$state.removeDuplicates().sink { states.append($0) }
        return ({ states }, cancellable)
    }

    @Test func startsIdle() {
        #expect(job().state == .idle)
        #expect(!job().isRunning)
    }

    @Test func movesThroughExtractingAndTranscribingToFinished() async throws {
        let job = job()
        let recorder = record(job)
        await job.start(try environment.clipRequest())?.value

        let brief = try #require(try environment.briefs().first)
        let states = recorder.states()
        #expect(states.first == .idle)
        #expect(states.dropFirst().first == .extracting)
        #expect(states.contains(.transcribing(fraction: 0, duration: brief.duration)))
        #expect(states.last == .finished(briefID: brief.id))
        #expect(!states.contains { if case .downloadingModel = $0 { true } else { false } })
        #expect(job.details?.title == "Quang hợp")
        #expect(!job.isRunning)
        withExtendedLifetime(recorder.cancellable) {}
    }

    @Test func downloadsTheModelFirstWhenNeeded() async throws {
        var transcriber = ScriptedSpeechTranscriber.sample
        transcriber.modelAvailability = .needsDownload
        let job = job(transcriber)
        let recorder = record(job)
        await job.start(try environment.clipRequest())?.value

        let states = recorder.states()
        #expect(states.contains(.downloadingModel(0.5)))
        let downloadIndex = try #require(states.firstIndex(of: .downloadingModel(1)))
        let extractIndex = try #require(states.firstIndex(of: .extracting))
        #expect(downloadIndex < extractIndex)
        if case .finished = states.last {} else { Issue.record("Expected finished, got \(String(describing: states.last))") }
        withExtendedLifetime(recorder.cancellable) {}
    }

    @Test func failsWithoutABriefWhenTheLanguageIsUnsupported() async throws {
        var transcriber = ScriptedSpeechTranscriber.sample
        transcriber.modelAvailability = .unavailable(reason: .unsupportedLocale)
        let job = job(transcriber)
        await job.start(try environment.clipRequest())?.value

        #expect(job.state == .failed(.unsupportedLanguage, step: .downloadModel, briefID: nil))
        #expect(try environment.briefs().isEmpty)
    }

    @Test func failsWithTheBriefWhenTranscriptionFails() async throws {
        let transcriber = ScriptedSpeechTranscriber(
            segments: [TranscriptSegment(text: "Xin chào.", start: 0, end: 3)],
            ending: .fail(.engineFailure(message: "boom"))
        )
        let job = job(transcriber)
        await job.start(try environment.clipRequest())?.value

        let brief = try #require(try environment.briefs().first)
        #expect(job.state == .failed(.transcriptionFailed, step: .transcribe, briefID: brief.id))
    }

    @Test func cancelStopsTheImportAndFailsTheBrief() async throws {
        let transcriber = ScriptedSpeechTranscriber(
            segments: [TranscriptSegment(text: "Xin chào.", start: 0, end: 3)],
            ending: .hang
        )
        let job = job(transcriber)
        let task = job.start(try environment.clipRequest())
        try await environment.waitUntil {
            if case .transcribing(let fraction, _) = job.state { fraction > 0 } else { false }
        }

        job.cancel()
        await task?.value

        let brief = try #require(try environment.briefs().first)
        #expect(job.state == .failed(.cancelled, step: .transcribe, briefID: brief.id))
        #expect(brief.status == .failed)
        #expect(!job.isRunning)
    }

    @Test func failsAtExtractionWhenTheFileHasNoAudio() async throws {
        let text = FileManager.default.temporaryDirectory.appending(path: "notes-\(UUID().uuidString).txt")
        try Data("hello".utf8).write(to: text)
        let job = job()
        await job.start(ImportRequest(url: text, title: "Notes", source: .file, locale: Locale(identifier: "en")))?.value

        #expect(job.state == .failed(.unsupportedFormat, step: .extractAudio, briefID: nil))
        #expect(FileManager.default.fileExists(atPath: text.path()))
    }

    @Test func deletesATemporaryCopyWhenDone() async throws {
        let copy = FileManager.default.temporaryDirectory.appending(path: "picked-\(UUID().uuidString).m4a")
        try FileManager.default.copyItem(at: try environment.clipRequest().url, to: copy)
        let request = ImportRequest(url: copy, title: "Video", source: .photos, locale: Locale(identifier: "en"), deletesFileWhenDone: true)

        await job().start(request)?.value

        #expect(!FileManager.default.fileExists(atPath: copy.path()))
        #expect(try environment.briefs().first?.status == .ready)
    }

    @Test func knowsWhichBriefIsRunningAndCanWaitForItToStop() async throws {
        let transcriber = ScriptedSpeechTranscriber(
            segments: [TranscriptSegment(text: "Xin chào.", start: 0, end: 3)],
            ending: .hang
        )
        let job = job(transcriber)
        job.start(try environment.clipRequest())
        try await environment.waitUntil { job.runningBriefID != nil }
        let brief = try #require(try environment.briefs().first)
        #expect(job.runningBriefID == brief.id)

        await job.cancelAndWait()

        #expect(!job.isRunning)
        #expect(job.runningBriefID == nil)
        #expect(brief.status == .failed)
    }

    @Test func ignoresASecondStartWhileRunning() async throws {
        let transcriber = ScriptedSpeechTranscriber(segments: [], ending: .hang)
        let job = job(transcriber)
        let first = job.start(try environment.clipRequest(title: "First"))
        let second = job.start(try environment.clipRequest(title: "Second"))

        #expect(first != nil)
        #expect(second == nil)
        #expect(job.details?.title == "First")
        job.cancel()
        await first?.value
    }

    @Test func retryTranscribesAFailedBriefAgain() async throws {
        let failing = ScriptedSpeechTranscriber(segments: [], ending: .fail(.engineFailure(message: "boom")))
        await job(failing).start(try environment.clipRequest())?.value
        let brief = try #require(try environment.briefs().first)
        #expect(brief.status == .failed)

        let job = job()
        await job.retry(brief)?.value

        #expect(brief.status == .ready)
        #expect(job.state == .finished(briefID: brief.id))
        #expect(job.details?.title == "Quang hợp")
    }

    @Test func resetReturnsToIdleOnlyWhenNotRunning() async throws {
        let job = job()
        await job.start(try environment.clipRequest())?.value
        job.reset()
        #expect(job.state == .idle)
        #expect(job.details == nil)
    }
}
