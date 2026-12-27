//
//  ImportTestEnvironment.swift
//  SmartBriefTests
//
//  An in-memory store, a temp audio folder and the 1-minute test clip,
//  wired into AppDependencies with a scripted transcriber.
//

import Foundation
import SwiftData
import Testing
@testable import SmartBrief

private final class ImportTestBundleToken {}

@MainActor
struct ImportTestEnvironment {
    let container: ModelContainer
    let extractor: AudioExtractor
    let recordings: RecordingStore
    let capture = FakeAudioCapture()
    let workDirectory: URL

    init() throws {
        container = try ModelContainer(
            for: Brief.self, BriefSegment.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        workDirectory = FileManager.default.temporaryDirectory.appending(path: "ImportTests-\(UUID().uuidString)")
        extractor = AudioExtractor(audioDirectory: workDirectory.appending(path: "Audio"))
        recordings = RecordingStore(directory: workDirectory.appending(path: "Recordings"))
    }

    var context: ModelContext { container.mainContext }

    func dependencies(
        _ transcriber: ScriptedSpeechTranscriber = .sample,
        languageModel: any LanguageModelProviding = RecordingLanguageModelProvider()
    ) -> AppDependencies {
        AppDependencies(
            container: container,
            extractor: extractor,
            transcriber: transcriber,
            languageModel: languageModel,
            recordings: recordings,
            capture: capture,
            space: RecordingSpace { nil },
            modelsDirectory: workDirectory.appending(path: "Models"),
            cachesDirectory: workDirectory.appending(path: "Caches")
        )
    }

    func importJob(
        _ transcriber: ScriptedSpeechTranscriber = .sample,
        languageModel: any LanguageModelProviding = RecordingLanguageModelProvider()
    ) -> ImportJob {
        let dependencies = dependencies(transcriber, languageModel: languageModel)
        return ImportJob(service: dependencies.importService, transcriber: transcriber, summaries: dependencies.summaries)
    }

    func recorder(freeBytes: @escaping @Sendable () -> Int64? = { nil }) -> RecordingController {
        RecordingController(
            store: recordings,
            capture: capture,
            space: RecordingSpace(freeBytes: freeBytes),
            audioDirectory: extractor.audioDirectory,
            context: context
        )
    }

    func clipRequest(title: String = "Quang hợp") throws -> ImportRequest {
        let url = try #require(Bundle(for: ImportTestBundleToken.self).url(forResource: "clip-en-1min", withExtension: "m4a"))
        return ImportRequest(url: url, title: title, source: .file, locale: Locale(identifier: "vi"))
    }

    func briefs() throws -> [Brief] {
        try context.fetch(FetchDescriptor<Brief>())
    }

    /// Waits on the main actor until `condition` holds, or fails after 30 seconds.
    /// Long, because a test that gives up frees the store while its import still runs, and that crashes every other test.
    func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(30)
        while !condition() {
            try #require(ContinuousClock.now < deadline, "Timed out")
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
