//
//  StorageServiceTests.swift
//  SmartBriefTests
//

import Foundation
import os
import SwiftData
import Testing
@testable import SmartBrief

@MainActor
struct StorageServiceTests {
    private let environment: ImportTestEnvironment
    private let transcriber = ScriptedSpeechTranscriber.sample
    private let dependencies: AppDependencies
    private let importJob: ImportJob
    private let model: StorageViewModel

    init() throws {
        environment = try ImportTestEnvironment()
        dependencies = environment.dependencies(transcriber)
        importJob = ImportJob(service: dependencies.importService, transcriber: transcriber)
        model = StorageViewModel(
            storage: dependencies.storage,
            importService: dependencies.importService,
            transcriber: transcriber,
            space: dependencies.space,
            recorder: dependencies.recorder,
            importJob: importJob
        )
    }

    @Test func missingFoldersCountAsNothing() async {
        #expect(await dependencies.storage.usage() == StorageUsage())
    }

    @Test func measuresEachFolder() async throws {
        try write(100_000, to: "Audio/a.m4a")
        try write(50_000, to: "Audio/b.m4a")
        try write(30_000, to: "Recordings/x/part-000001.caf")
        try write(200_000, to: "Models/large/deep/weights.bin")
        try write(400_000, to: "Caches/compiled/model.bin")
        let usage = await dependencies.storage.usage()
        // Files take whole disk blocks, so sizes are a little larger than their content.
        #expect((150_000...170_000).contains(usage.audio))
        #expect((100_000...110_000).contains(try #require(usage.audioFiles["a.m4a"])))
        #expect((30_000...40_000).contains(usage.unfinishedRecordings))
        #expect((200_000...210_000).contains(usage.models))
        #expect((400_000...410_000).contains(usage.temporary))
        #expect(usage.total == usage.audio + usage.unfinishedRecordings + usage.models + usage.temporary)
    }

    @Test func deletingAudioKeepsTheTranscript() async throws {
        let brief = try await importedBrief()
        let audio = try #require(brief.audioURL(in: environment.extractor.audioDirectory))
        let text = brief.transcriptText
        await model.deleteAudio(of: [brief])
        #expect(!FileManager.default.fileExists(atPath: audio.path))
        #expect(brief.audioFileName == nil)
        #expect(brief.status == .ready)
        #expect(brief.transcriptText == text && !text.isEmpty)
        #expect(model.usage?.audio == 0)
        #expect(!model.didFail)
    }

    @Test(arguments: [BriefStatus.failed, .transcribing, .importing])
    func audioWithoutATranscriptIsNeverDeleted(status: BriefStatus) async throws {
        let brief = try await importedBrief()
        brief.status = status
        await model.deleteAudio(of: [brief])
        let audio = try #require(brief.audioURL(in: environment.extractor.audioDirectory))
        #expect(FileManager.default.fileExists(atPath: audio.path))
        #expect(model.didFail)
    }

    @Test func clearingTemporaryFilesTouchesNothingElse() async throws {
        try write(10_000, to: "Audio/a.m4a")
        try write(10_000, to: "Recordings/x/part-000001.caf")
        try write(10_000, to: "Models/large/weights.bin")
        try write(10_000, to: "Caches/compiled/model.bin")
        await model.clearTemporaryFiles()
        let usage = try #require(model.usage)
        #expect(usage.temporary == 0)
        #expect(usage.audio > 0 && usage.unfinishedRecordings > 0 && usage.models > 0)
        #expect(FileManager.default.fileExists(atPath: dependencies.storage.cachesDirectory.path))
    }

    @Test func nothingTheModelNeedsIsDeletedWhileRecording() async throws {
        try write(10_000, to: "Caches/compiled/model.bin")
        await dependencies.recorder.start(locale: Locale(identifier: "vi"))
        #expect(model.isModelInUse)
        await model.deleteModels()
        await model.clearTemporaryFiles()
        #expect(transcriber.removals.withLock { $0 } == 0)
        #expect(await dependencies.storage.usage().temporary > 0)

        _ = await dependencies.recorder.finish()
        #expect(!model.isModelInUse)
        await model.deleteModels()
        #expect(transcriber.removals.withLock { $0 } == 1)
    }

    @Test func theModelIsInUseWhileImporting() async throws {
        let task = try #require(importJob.start(try environment.clipRequest()))
        #expect(model.isModelInUse)
        await task.value
        #expect(!model.isModelInUse)
    }

    @Test func whisperModelsAreDeletedAndForgotten() async throws {
        let suite = "StorageServiceTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let models = environment.workDirectory.appending(path: "Models", directoryHint: .isDirectory)
        try write(10_000, to: "Models/tiny/weights.bin")
        defaults.set("tiny", forKey: "whisperkit.folder.tiny")
        let whisper = WhisperKitTranscriber(modelName: "tiny", modelsDirectory: models, defaults: defaults)
        let vietnamese = Locale(identifier: "vi")
        #expect(await whisper.availability(for: vietnamese) == .available)

        try await whisper.removeDownloadedModels()

        #expect(await whisper.availability(for: vietnamese) == .needsDownload)
        #expect(!FileManager.default.fileExists(atPath: models.path))
        try await whisper.removeDownloadedModels()
    }

    private func importedBrief() async throws -> Brief {
        try await dependencies.importService.importMedia(
            at: environment.clipRequest().url, title: "Clip", source: .file, locale: Locale(identifier: "vi")
        )
    }

    private func write(_ count: Int, to path: String) throws {
        let url = environment.workDirectory.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: count).write(to: url)
    }
}
