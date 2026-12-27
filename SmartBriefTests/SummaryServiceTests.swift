//
//  SummaryServiceTests.swift
//  SmartBriefTests
//

import Foundation
import SwiftData
import Testing
@testable import SmartBrief

@MainActor
struct SummaryServiceTests {
    private let environment: ImportTestEnvironment

    init() throws {
        environment = try ImportTestEnvironment()
    }

    private func importedBrief(_ model: RecordingLanguageModelProvider) async throws -> (Brief, ImportJob) {
        let job = environment.importJob(languageModel: model)
        await job.start(try environment.clipRequest())?.value
        return (try #require(try environment.briefs().first), job)
    }

    @Test func importEndsWithASavedSummary() async throws {
        let (brief, job) = try await importedBrief(RecordingLanguageModelProvider())
        #expect(brief.summary?.title == "Title")
        #expect(brief.summaryFailure == nil)
        #expect(brief.title == "Quang hợp")
        #expect(job.state == .finished(briefID: brief.id))
    }

    @Test func turnedOffModelKeepsTheTranscriptAndSaysWhy() async throws {
        let model = RecordingLanguageModelProvider(availability: .unavailable(reason: .disabledByUser))
        let (brief, job) = try await importedBrief(model)
        #expect(brief.status == .ready)
        #expect(!brief.segments.isEmpty)
        #expect(brief.summary == nil)
        #expect(brief.summaryFailure == .turnedOff)
        #expect(model.requests.isEmpty)
        #expect(job.state == .finished(briefID: brief.id))
    }

    @Test func summaryAloneCanBeTriedAgain() async throws {
        let (brief, job) = try await importedBrief(RecordingLanguageModelProvider(errors: [.engineFailure(message: "boom")]))
        #expect(brief.summaryFailure == .failed)
        let segments = brief.segments.count

        await job.summarize(brief)?.value

        #expect(brief.summary != nil)
        #expect(brief.summaryFailure == nil)
        #expect(brief.segments.count == segments)
    }

    @Test func aFailedNewSummaryKeepsTheOldOne() async throws {
        let (brief, _) = try await importedBrief(RecordingLanguageModelProvider())
        let old = brief.summary
        await environment.importJob(languageModel: RecordingLanguageModelProvider(errors: Array(repeating: .contentBlocked, count: 10))).summarize(brief)?.value
        #expect(brief.summary == old)
        #expect(brief.summaryFailure == .blocked)
    }

    @Test func stoppingTheSummaryKeepsTheTranscript() async throws {
        let job = environment.importJob(languageModel: RecordingLanguageModelProvider(hangs: true))
        job.start(try environment.clipRequest())
        try await environment.waitUntil { job.state == .summarizing(fraction: 0) }

        await job.cancelAndWait()

        let brief = try #require(try environment.briefs().first)
        #expect(brief.status == .ready)
        #expect(brief.summaryFailure == .cancelled)
        #expect(!job.isRunning)
    }

    @Test func stoppingANewSummaryKeepsTheOldOneWithoutAWarning() async throws {
        let (brief, _) = try await importedBrief(RecordingLanguageModelProvider())
        let old = brief.summary
        let job = environment.importJob(languageModel: RecordingLanguageModelProvider(hangs: true))
        job.summarize(brief)
        try await environment.waitUntil { job.state == .summarizing(fraction: 0) }

        await job.cancelAndWait()

        #expect(brief.summary == old)
        #expect(brief.summaryFailure == nil)
    }

    @Test func recordingIsNamedAfterItsFirstSummaryOnly() async throws {
        let brief = Brief(title: "Recording 27 Dec", source: .recording, locale: Locale(identifier: "en"))
        environment.context.insert(brief)
        brief.append(TranscriptSegment(text: "Plants use light.", start: 0, end: 3))
        let summaries = environment.dependencies().summaries

        await summaries.summarize(brief)
        #expect(brief.title == "Title")

        brief.title = "My own name"
        await summaries.summarize(brief)
        #expect(brief.title == "My own name")
    }

    @Test func transcribingAgainClearsTheOldSummary() async throws {
        let (brief, _) = try await importedBrief(RecordingLanguageModelProvider())
        brief.resetForRetry()
        #expect(brief.summary == nil)
    }

    @Test func sharedTextListsThePointsWithTheirTimes() {
        let summary = LectureSummary(
            title: "Cells",
            sentence: "Cells need energy.",
            points: [
                KeyPoint(title: "Energy", detail: "It comes from sugar.", start: 754),
                KeyPoint(title: "Walls", detail: "Plants have them.", start: nil),
            ],
            isPartial: false
        )
        #expect(summary.sharedText == """
        # Cells

        Cells need energy.

        - **Energy** (12:34): It comes from sugar.
        - **Walls**: Plants have them.
        """)
    }
}
