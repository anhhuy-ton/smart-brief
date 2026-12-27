//
//  AppCoordinatorTests.swift
//  SmartBriefTests
//

import Foundation
import AtlasDesign
import Testing
@testable import SmartBrief

@MainActor
struct AppCoordinatorTests {
    private let environment: ImportTestEnvironment

    init() throws {
        environment = try ImportTestEnvironment()
    }

    private func coordinator(_ transcriber: ScriptedSpeechTranscriber = .sample) -> AppCoordinator {
        AppCoordinator(dependencies: environment.dependencies(transcriber))
    }

    @Test func startsOnLibraryWithNothingPresented() {
        let coordinator = coordinator()
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.presentation == nil)
    }

    @Test func showBriefOpensTheTranscriptWhenThereIsNothingToSummarize() {
        let coordinator = coordinator()
        let id = UUID()
        coordinator.showBrief(id)
        #expect(coordinator.path == [.transcript(id)])
    }

    @Test func showImportPresentsTheImportSheet() {
        let coordinator = coordinator()
        coordinator.showImport()
        #expect(coordinator.presentation == .sheet(.importMedia))
    }

    @Test func startImportClosesTheSheetAndShowsProgress() async throws {
        let coordinator = coordinator(ScriptedSpeechTranscriber(segments: [], ending: .hang))
        coordinator.showImport()
        coordinator.startImport(try environment.clipRequest())

        #expect(coordinator.presentation == nil)
        #expect(coordinator.path == [.processing])

        // Let the job stop before the in-memory store goes away with this test.
        coordinator.importJob.cancel()
        try await environment.waitUntil { !coordinator.importJob.isRunning }
    }

    @Test func finishedImportReplacesProgressWithTheSummary() async throws {
        let coordinator = coordinator()
        coordinator.startImport(try environment.clipRequest())
        try await environment.waitUntil { !coordinator.importJob.isRunning }

        let brief = try #require(try environment.briefs().first)
        #expect(coordinator.path == [.summary(brief.id)])
    }

    @Test func failedImportStaysOnProgressUntilClosed() async throws {
        let failing = ScriptedSpeechTranscriber(segments: [], ending: .fail(.engineFailure(message: "boom")))
        let coordinator = coordinator(failing)
        coordinator.startImport(try environment.clipRequest())
        try await environment.waitUntil { !coordinator.importJob.isRunning }
        #expect(coordinator.path == [.processing])

        coordinator.closeImport()
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.importJob.state == .idle)
    }

    @Test func retryFromTranscriptShowsProgressThenTheSummary() async throws {
        let failing = ScriptedSpeechTranscriber(segments: [], ending: .fail(.engineFailure(message: "boom")))
        await environment.importJob(failing)
            .start(try environment.clipRequest())?.value
        let brief = try #require(try environment.briefs().first)

        let coordinator = coordinator()
        coordinator.showBrief(brief.id)
        coordinator.retry(brief.id)
        #expect(coordinator.path == [.processing])
        try await environment.waitUntil { !coordinator.importJob.isRunning }
        #expect(coordinator.path == [.summary(brief.id)])
        #expect(brief.status == .ready)
    }

    @Test func deleteBriefRemovesItAndLeavesItsTranscript() async throws {
        await environment.importJob()
            .start(try environment.clipRequest())?.value
        let brief = try #require(try environment.briefs().first)
        let coordinator = coordinator()
        coordinator.showBrief(brief.id)
        coordinator.push(.transcript(brief.id, start: 12))
        #expect(coordinator.path == [.summary(brief.id), .transcript(brief.id, start: 12)])

        coordinator.deleteBrief(brief.id)

        #expect(try environment.briefs().isEmpty)
        #expect(coordinator.path.isEmpty)
    }

    @Test func deletingTheBriefBeingTranscribedStopsTheImportFirst() async throws {
        let transcriber = ScriptedSpeechTranscriber(
            segments: [TranscriptSegment(text: "Xin chào.", start: 0, end: 3)],
            ending: .hang
        )
        let coordinator = coordinator(transcriber)
        coordinator.startImport(try environment.clipRequest())
        try await environment.waitUntil { coordinator.importJob.runningBriefID != nil }
        let brief = try #require(try environment.briefs().first)
        let audioURL = try #require(brief.audioURL(in: environment.extractor.audioDirectory))

        await coordinator.deleteBrief(brief.id)?.value

        #expect(!coordinator.importJob.isRunning)
        #expect(coordinator.importJob.state == .idle)
        #expect(try environment.briefs().isEmpty)
        #expect(coordinator.path.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: audioURL.path()))
    }
}
