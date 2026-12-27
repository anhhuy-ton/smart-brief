//
//  WhisperKitTranscriber.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation
import os
@preconcurrency import WhisperKit

actor WhisperKitTranscriber: SpeechTranscribing {

    static let defaultModelsDirectory = URL.applicationSupportDirectory.appending(path: "WhisperModels", directoryHint: .isDirectory)

    nonisolated let engine = SpeechEngine.whisperKit

    private let modelName: String
    private let modelsDirectory: URL
    private let defaults: UserDefaults
    private var pipelineTask: Task<WhisperKit, Error>?
    private var isPipelineBusy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(
        modelName: String,
        modelsDirectory: URL = WhisperKitTranscriber.defaultModelsDirectory,
        defaults: UserDefaults = .standard
    ) {
        self.modelName = modelName
        self.modelsDirectory = modelsDirectory
        self.defaults = defaults
    }

    private var storageKey: String {
        "whisperkit.folder.\(modelName)"
    }

    static var recommendedModelName: String { WhisperKit.recommendedModels().default }

    func availability(for locale: Locale) async -> ProviderAvailability {
        guard languageCode(for: locale) != nil else {
            return .unavailable(reason: .unsupportedLocale)
        }

        return downloadedModelFolder() == nil ? .needsDownload : .available
    }

    nonisolated func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.downloadAndLoad { progress in continuation.yield(progress) }
                    continuation.yield(1.0)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in task.cancel() }
        }
    }

    nonisolated func transcribe(fileAt url: URL, locale: Locale) -> AsyncThrowingStream<TranscriptSegment, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.transcribeFile(at: url, locale: locale) { segment in
                        continuation.yield(segment)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func transcribe(samples: [Float], locale: Locale) async throws -> String {
        guard let language = languageCode(for: locale) else { throw AIError.unsupportedLocale }
        guard let folder = downloadedModelFolder() else { throw AIError.unavailable(reason: .modelNotReady) }
        let pipeline = try await loadedPipeline(from: folder)
        await acquirePipeline()
        defer { releasePipeline() }
        try Task.checkCancellation()

        // One quick pass: the next one, a moment later, corrects mistakes.
        let options = DecodingOptions(
            task: .transcribe,
            language: language,
            temperatureFallbackCount: 0,
            detectLanguage: false,
            skipSpecialTokens: true,
            withoutTimestamps: true
        )
        let results = try await pipeline.transcribe(audioArray: samples, decodeOptions: options)
        let text = results.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        let duration = TimeInterval(samples.count) / TimeInterval(WhisperKit.sampleRate)
        return MadeUpSpeech.isLikely(text, lasting: duration) ? "" : text
    }

    func unloadModel() async {
        await acquirePipeline()
        defer { releasePipeline() }
        pipelineTask = nil
    }

    func models() async -> [SpeechModel] {
        let active = downloadedModelFolder()
        let found = (try? FileManager.default.contentsOfDirectory(
            at: downloadsDirectory, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        )) ?? []
        let activeID = active?.lastPathComponent ?? modelName
        let others = found.filter { $0.lastPathComponent != activeID }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        let partial = found.first { $0.lastPathComponent == activeID }

        let state: SpeechModel.State = active != nil ? .active : partial != nil ? .incomplete : .notDownloaded
        return [describe(activeID, state: state, folder: active ?? partial)]
            + others.map { describe($0.lastPathComponent, state: .unused, folder: $0) }
    }

    func removeModel(_ model: SpeechModel) async throws {
        await acquirePipeline()
        defer { releasePipeline() }
        if model.state != .unused {
            pipelineTask = nil
            defaults.removeObject(forKey: storageKey)
        }
        // The downloader's notes on these files would otherwise outlive them.
        try? FileManager.default.removeItem(at: downloadsDirectory.appending(path: ".cache/huggingface/download/\(model.id)"))
        guard let folder = model.folder, FileManager.default.fileExists(atPath: folder.path) else { return }
        try FileManager.default.removeItem(at: folder)
    }

    private func describe(_ id: String, state: SpeechModel.State, folder: URL?) -> SpeechModel {
        SpeechModel(
            id: id,
            name: WhisperModelName.readable(id),
            state: state,
            isEnglishOnly: WhisperModelName.isEnglishOnly(id),
            folder: folder,
            downloadedAt: folder.flatMap { try? $0.resourceValues(forKeys: [.creationDateKey]).creationDate }
        )
    }

    /// Where WhisperKit keeps one folder for each model.
    private var downloadsDirectory: URL {
        modelsDirectory.appending(path: "models/argmaxinc/whisperkit-coreml", directoryHint: .isDirectory)
    }

    /// WhisperKit reports segments through one shared callback, so live text and a file must not run together.
    private func acquirePipeline() async {
        guard isPipelineBusy else {
            isPipelineBusy = true
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    private func releasePipeline() {
        if waiters.isEmpty {
            isPipelineBusy = false
        } else {
            waiters.removeFirst().resume()
        }
    }

    private func downloadAndLoad(progress: @escaping @Sendable (Double) -> Void) async throws {
        let folder: URL

        if let downloaded = downloadedModelFolder() {
            folder = downloaded
        } else {
            folder = try await WhisperKit.download(variant: modelName, downloadBase: modelsDirectory) { percentage in
                progress(percentage.fractionCompleted * 0.9)
            }
            saveModelFolder(folder)
        }

        _ = try await loadedPipeline(from: folder)
    }

    /// Yields each segment as soon as WhisperKit finishes the window it belongs to,
    /// so callers can show progress during long files. Windows run in parallel,
    /// so segments may arrive out of order. If WhisperKit reports nothing while it
    /// works, the final result is yielded at the end instead.
    private func transcribeFile(
        at url: URL,
        locale: Locale,
        yield: @escaping @Sendable (TranscriptSegment) -> Void
    ) async throws {
        guard let language = languageCode(for: locale) else {
            throw AIError.unsupportedLocale
        }
        guard let folder = downloadedModelFolder() else {
            throw AIError.unavailable(reason: .modelNotReady)
        }
        let pipeline = try await loadedPipeline(from: folder)
        await acquirePipeline()
        defer { releasePipeline() }
        try Task.checkCancellation()
        let decodeOptions = DecodingOptions(
            task: .transcribe,
            language: language,
            detectLanguage: false,
            skipSpecialTokens: true,
            chunkingStrategy: .vad
        )

        let didStream = OSAllocatedUnfairLock(initialState: false)
        pipeline.segmentDiscoveryCallback = { segments in
            for segment in segments.map(TranscriptSegment.init) where segment.isSpeech {
                didStream.withLock { $0 = true }
                yield(segment)
            }
        }
        defer { pipeline.segmentDiscoveryCallback = nil }

        let results = try await pipeline.transcribe(
            audioPath: url.path,
            audioInputOptions: AudioInputOptions(audioLoadingMode: .incremental),
            decodeOptions: decodeOptions
        )

        guard !didStream.withLock({ $0 }) else { return }
        results
            .flatMap(\.segments)
            .map(TranscriptSegment.init)
            .filter(\.isSpeech)
            .sorted { $0.start < $1.start }
            .forEach(yield)
    }

    private func languageCode(for locale: Locale) -> String? {
        guard let code = locale.language.languageCode?.identifier,
              Constants.languageCodes.contains(code)
        else {
            return nil
        }

        let isEnglishOnlyModel = modelName.hasSuffix(".en")

        return isEnglishOnlyModel && code != "en" ? nil : code
    }

    private func downloadedModelFolder() -> URL? {
        guard let relativePath = defaults.string(forKey: storageKey) else {
            return nil
        }

        let folder = modelsDirectory.appending(path: relativePath, directoryHint: .isDirectory)

        return FileManager.default.fileExists(atPath: folder.path) ? folder : nil
    }

    private func saveModelFolder(_ folder: URL) {
        let base = modelsDirectory.resolvingSymlinksInPath().pathComponents
        let full = folder.resolvingSymlinksInPath().pathComponents
        guard full.starts(with: base) else { return }

        defaults.set(full.dropFirst(base.count).joined(separator: "/"), forKey: storageKey)
    }

    private func loadedPipeline(from folder: URL) async throws -> WhisperKit {
        if let pipelineTask {
            return try await pipelineTask.value
        }

        let config = WhisperKitConfig(
            model: modelName,
            modelFolder: folder.path,
            verbose: false,
            prewarm: true,
            load: true,
            download: false
        )

        let task = Task { try await WhisperKit(config) }
        pipelineTask = task

        do {
            return try await task.value
        } catch {
            pipelineTask = nil
            throw error
        }
    }
}

private nonisolated extension TranscriptSegment {
    init(_ segment: TranscriptionSegment) {
        self.init(
            text: segment.text.trimmingCharacters(in: .whitespacesAndNewlines),
            start: TimeInterval(segment.start),
            end: TimeInterval(segment.end)
        )
    }

    var isSpeech: Bool {
        !text.isEmpty && !MadeUpSpeech.isLikely(text, lasting: end - start)
    }
}
