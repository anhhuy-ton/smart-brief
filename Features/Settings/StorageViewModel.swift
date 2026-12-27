//
//  StorageViewModel.swift
//  SmartBrief
//

import Combine
import Foundation

@MainActor
final class StorageViewModel: ObservableObject {
    /// Nil until measured for the first time.
    @Published private(set) var usage: StorageUsage?
    @Published private(set) var models: [SpeechModel] = []
    @Published private(set) var freeBytes: Int64?
    @Published private(set) var isDeleting = false
    /// A recording or an import needs the model, so it cannot be deleted now.
    @Published private(set) var isModelInUse = false
    @Published var didFail = false

    private let storage: StorageService
    private let importService: ImportService
    private let transcriber: any SpeechTranscribing
    private let space: RecordingSpace

    init(
        storage: StorageService,
        importService: ImportService,
        transcriber: any SpeechTranscribing,
        space: RecordingSpace,
        recorder: RecordingController,
        importJob: ImportJob
    ) {
        self.storage = storage
        self.importService = importService
        self.transcriber = transcriber
        self.space = space
        recorder.$state
            .combineLatest(importJob.$isRunning) { state, isImporting in state != .idle || isImporting }
            .assign(to: &$isModelInUse)
    }

    func measure() async {
        freeBytes = space.freeBytes()
        let models = await transcriber.models()
        self.models = models
        usage = await storage.usage(of: models)
    }

    /// Keeps the Briefs and their transcripts.
    func deleteAudio(of briefs: [Brief]) async {
        await delete { for brief in briefs { try importService.deleteAudio(of: brief) } }
    }

    func deleteModel(_ model: SpeechModel) async {
        guard !isModelInUse else { return }
        await delete { try await transcriber.removeModel(model) }
    }

    func clearTemporaryFiles() async {
        guard !isModelInUse else { return }
        await delete {
            // The loaded model reads its files from the caches folder.
            await transcriber.unloadModel()
            try await storage.clearTemporaryFiles()
        }
    }

    private func delete(_ work: () async throws -> Void) async {
        guard !isDeleting else { return }
        isDeleting = true
        do { try await work() } catch { didFail = true }
        await measure()
        isDeleting = false
    }
}
