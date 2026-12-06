//
//  BriefModelTests.swift
//  SmartBriefTests
//

import Foundation
import SwiftData
import Testing
@testable import SmartBrief

@MainActor
struct BriefModelTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try ModelContainer(
            for: Brief.self, BriefSegment.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = container.mainContext
    }

    private func makeBrief(locale: String = "vi") -> Brief {
        let brief = Brief(title: "Lecture", source: .file, locale: Locale(identifier: locale))
        context.insert(brief)
        return brief
    }

    @Test func newBriefStartsImportingWithNoSegments() {
        let brief = makeBrief()
        #expect(brief.status == .importing)
        #expect(brief.source == .file)
        #expect(brief.segments.isEmpty)
        #expect(brief.audioFileName == nil)
        #expect(brief.failureMessage == nil)
        #expect(brief.duration == 0)
    }

    @Test func keepsTheLocaleTheUserPicked() {
        #expect(makeBrief(locale: "vi").locale.identifier == "vi")
        #expect(makeBrief(locale: "en").locale.identifier == "en")
    }

    @Test func statusChangesAreSavedAsRawValues() throws {
        let brief = makeBrief()
        brief.status = .transcribing
        #expect(brief.statusRaw == "transcribing")

        try context.save()
        let ready = BriefStatus.ready.rawValue
        brief.status = .ready
        try context.save()
        let fetched = try context.fetch(FetchDescriptor<Brief>(predicate: #Predicate { $0.statusRaw == ready }))
        #expect(fetched.count == 1)
    }

    @Test func orderedSegmentsAreSortedByStartTime() {
        let brief = makeBrief()
        brief.append(TranscriptSegment(text: "second", start: 5, end: 9))
        brief.append(TranscriptSegment(text: "first", start: 0, end: 5))
        brief.append(TranscriptSegment(text: "third", start: 9, end: 12))

        #expect(brief.orderedSegments.map(\.text) == ["first", "second", "third"])
        #expect(brief.transcriptText == "first second third")
    }

    @Test func appendedSegmentPointsBackToItsBrief() {
        let brief = makeBrief()
        brief.append(TranscriptSegment(text: "hello", start: 0, end: 1))
        #expect(brief.segments.first?.brief === brief)
        #expect(brief.segments.first?.end == 1)
    }

    @Test func deletingABriefDeletesItsSegments() throws {
        let brief = makeBrief()
        brief.append(TranscriptSegment(text: "a", start: 0, end: 1))
        brief.append(TranscriptSegment(text: "b", start: 1, end: 2))
        try context.save()

        context.delete(brief)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Brief>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<BriefSegment>()) == 0)
    }

    @Test func markFailedKeepsTheReason() {
        let brief = makeBrief()
        brief.markFailed("Cancelled")
        #expect(brief.status == .failed)
        #expect(brief.failureMessage == "Cancelled")
    }

    @Test func resetForRetryClearsTheOldAttempt() throws {
        let brief = makeBrief()
        brief.append(TranscriptSegment(text: "partial", start: 0, end: 1))
        brief.markFailed("Cancelled")
        try context.save()

        brief.resetForRetry()
        try context.save()

        #expect(brief.status == .importing)
        #expect(brief.failureMessage == nil)
        #expect(brief.segments.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<BriefSegment>()) == 0)
    }

    @Test func audioURLIsBuiltFromTheFileName() {
        let brief = makeBrief()
        let folder = URL(filePath: "/tmp/Audio", directoryHint: .isDirectory)
        #expect(brief.audioURL(in: folder) == nil)

        brief.audioFileName = "abc.m4a"
        #expect(brief.audioURL(in: folder) == URL(filePath: "/tmp/Audio/abc.m4a"))
    }
}
