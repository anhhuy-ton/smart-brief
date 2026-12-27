//
//  ImportServiceTests.swift
//  SmartBriefTests
//

import Foundation
import SwiftData
import Testing
@testable import SmartBrief

private final class ImportServiceBundleToken {}

@MainActor
struct ImportServiceTests {
    /// Must be kept: a ModelContext does not keep its container alive.
    private let container: ModelContainer
    private let context: ModelContext
    private let extractor: AudioExtractor
    private let workDirectory: URL

    init() throws {
        container = try ModelContainer(
            for: Brief.self, BriefSegment.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = container.mainContext
        workDirectory = FileManager.default.temporaryDirectory.appending(path: "ImportServiceTests-\(UUID().uuidString)")
        extractor = AudioExtractor(audioDirectory: workDirectory.appending(path: "Audio"))
    }

    private func service(_ transcriber: ScriptedSpeechTranscriber = .sample) -> ImportService {
        ImportService(extractor: extractor, transcriber: transcriber, context: context)
    }

    private func clipURL() throws -> URL {
        try #require(Bundle(for: ImportServiceBundleToken.self).url(forResource: "clip-en-1min", withExtension: "m4a"))
    }

    private func importClip(with service: ImportService, onProgress: (Double) -> Void = { _ in }) async throws -> Brief {
        try await service.importMedia(
            at: clipURL(), title: "Quang hợp", source: .file,
            locale: Locale(identifier: "vi"), onProgress: onProgress
        )
    }

    private func onlyBrief() throws -> Brief {
        let briefs = try context.fetch(FetchDescriptor<Brief>())
        try #require(briefs.count == 1)
        return briefs[0]
    }

    @Test func importsAndTranscribesAFile() async throws {
        let brief = try await importClip(with: service())

        #expect(brief.status == .ready)
        #expect(brief.title == "Quang hợp")
        #expect(brief.source == .file)
        #expect(brief.locale.identifier == "vi")
        #expect((9...12).contains(brief.duration))
        #expect(brief.audioFileName != nil)
        #expect(brief.transcriptText == "Xin chào. Hôm nay học quang hợp. Hết.")
        #expect(try context.fetchCount(FetchDescriptor<BriefSegment>()) == 3)
        #expect(!context.hasChanges, "Everything should be saved")
    }

    @Test func reportsProgressUpToOne() async throws {
        var progress: [Double] = []
        _ = try await importClip(with: service()) { progress.append($0) }

        #expect(progress == progress.sorted())
        #expect(progress.last == 1)
        #expect(progress.count >= 3)
    }

    @Test func progressNeverGoesBackWhenSegmentsArriveOutOfOrder() async throws {
        let transcriber = ScriptedSpeechTranscriber(segments: [
            TranscriptSegment(text: "Hai.", start: 5, end: 8),
            TranscriptSegment(text: "Một.", start: 0, end: 4),
            TranscriptSegment(text: "Ba.", start: 8, end: 10),
        ])
        var progress: [Double] = []
        let brief = try await importClip(with: service(transcriber)) { progress.append($0) }

        #expect(progress == progress.sorted())
        #expect(brief.transcriptText == "Một. Hai. Ba.")
    }

    @Test func reportsTheNewBriefBeforeAnyProgress() async throws {
        var events: [String] = []
        var created: Brief?
        let brief = try await service().importMedia(
            at: clipURL(), title: "Quang hợp", source: .file, locale: Locale(identifier: "vi"),
            onCreated: { created = $0; events.append("created") },
            onProgress: { _ in events.append("progress") }
        )

        #expect(created === brief)
        #expect(events.first == "created")
        #expect(events.filter { $0 == "created" }.count == 1)
    }

    @Test func doesNotReportABriefWhenTheFileCannotBeRead() async throws {
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        let text = workDirectory.appending(path: "notes.txt")
        try Data("hello".utf8).write(to: text)
        var created = false

        await #expect(throws: AudioExtractionError.self) {
            _ = try await service().importMedia(
                at: text, title: "Notes", source: .file, locale: Locale(identifier: "en"),
                onCreated: { _ in created = true }
            )
        }
        #expect(!created)
    }

    @Test func failsTheBriefWhenTranscriptionFails() async throws {
        let transcriber = ScriptedSpeechTranscriber(
            segments: [TranscriptSegment(text: "Xin chào.", start: 0, end: 3)],
            ending: .fail(.engineFailure(message: "boom"))
        )
        await #expect(throws: AIError.self) {
            _ = try await importClip(with: service(transcriber))
        }

        let brief = try onlyBrief()
        #expect(brief.status == .failed)
        #expect(brief.failure == .transcriptionFailed)
    }

    @Test func failsWhenNoSpeechIsFound() async throws {
        await #expect(throws: AIError.self) {
            _ = try await importClip(with: service(ScriptedSpeechTranscriber(segments: [])))
        }
        let brief = try onlyBrief()
        #expect(brief.status == .failed)
        #expect(brief.failure == .noSpeech)
    }

    @Test func explainsAMissingSpeechModel() async throws {
        let transcriber = ScriptedSpeechTranscriber(segments: [], ending: .fail(.unavailable(reason: .modelNotReady)))
        await #expect(throws: AIError.self) {
            _ = try await importClip(with: service(transcriber))
        }
        #expect(try onlyBrief().failure == .modelNotReady)
    }

    @Test func createsNoBriefWhenTheFileCannotBeRead() async throws {
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        let text = workDirectory.appending(path: "notes.txt")
        try Data("hello".utf8).write(to: text)

        await #expect(throws: AudioExtractionError.unsupportedFormat("txt")) {
            _ = try await service().importMedia(at: text, title: "Notes", source: .file, locale: Locale(identifier: "en"))
        }
        #expect(try context.fetchCount(FetchDescriptor<Brief>()) == 0)
    }

    @Test func cancellingMarksTheBriefFailed() async throws {
        let transcriber = ScriptedSpeechTranscriber(
            segments: [TranscriptSegment(text: "Xin chào.", start: 0, end: 3)],
            ending: .hang
        )
        let service = service(transcriber)
        let clip = try clipURL()
        let task = Task {
            try await service.importMedia(at: clip, title: "Quang hợp", source: .file, locale: Locale(identifier: "vi"))
        }

        let deadline = ContinuousClock.now + .seconds(30)
        while try context.fetchCount(FetchDescriptor<BriefSegment>()) == 0, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        task.cancel()

        await #expect(throws: CancellationError.self) {
            _ = try await task.value
        }
        let brief = try onlyBrief()
        #expect(brief.status == .failed)
        #expect(brief.failure == .cancelled)
    }

    @Test func retryReplacesTheOldAttempt() async throws {
        let failing = ScriptedSpeechTranscriber(
            segments: [TranscriptSegment(text: "dở", start: 0, end: 3)],
            ending: .fail(.engineFailure(message: "boom"))
        )
        await #expect(throws: AIError.self) {
            _ = try await importClip(with: service(failing))
        }
        let brief = try onlyBrief()

        var progress: [Double] = []
        try await service().retry(brief) { progress.append($0) }

        #expect(brief.status == .ready)
        #expect(brief.failure == nil)
        #expect(brief.transcriptText == "Xin chào. Hôm nay học quang hợp. Hết.")
        #expect(try context.fetchCount(FetchDescriptor<BriefSegment>()) == 3)
        #expect(progress.last == 1)
    }

    @Test func deleteRemovesTheBriefItsSegmentsAndItsAudio() async throws {
        let service = service()
        let brief = try await importClip(with: service)
        let audioURL = try #require(brief.audioURL(in: extractor.audioDirectory))
        #expect(FileManager.default.fileExists(atPath: audioURL.path))

        try service.delete(brief)

        #expect(try context.fetchCount(FetchDescriptor<Brief>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<BriefSegment>()) == 0)
        #expect(!FileManager.default.fileExists(atPath: audioURL.path))
    }
}
