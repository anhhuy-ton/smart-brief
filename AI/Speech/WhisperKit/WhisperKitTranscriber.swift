//
//  WhisperKitTranscriber.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation
@preconcurrency import WhisperKit

actor WhisperKitTranscriber: SpeechTranscribing {

    nonisolated let engine = SpeechEngine.whisperKit

    private let modelName: String
    private let modelsDirectory: URL
    private let defaults: UserDefaults
    private var pipelineTask: Task<WhisperKit, Error>?

    init(
        modelName: String,
        modelsDirectory: URL = .applicationSupportDirectory.appending(path: "WhisperModels", directoryHint: .isDirectory),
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
                    for segment in try await self.transcribeFile(at: url, locale: locale) {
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

    private func transcribeFile(at url: URL, locale: Locale) async throws -> [TranscriptSegment] {
        guard let language = languageCode(for: locale) else {
            throw AIError.unsupportedLocale
        }
        guard let folder = downloadedModelFolder() else {
            throw AIError.unavailable(reason: .modelNotReady)
        }
        let pipeline = try await loadedPipeline(from: folder)
        let decodeOptions = DecodingOptions(
            task: .transcribe,
            language: language,
            detectLanguage: false,
            skipSpecialTokens: true,
            chunkingStrategy: .vad
        )

        let results = try await pipeline.transcribe(
            audioPath: url.path,
            audioInputOptions: AudioInputOptions(audioLoadingMode: .incremental),
            decodeOptions: decodeOptions
        )

        return results
            .flatMap(\.segments)
            .map(TranscriptSegment.init)
            .filter { !$0.text.isEmpty }
            .sorted { $0.start < $1.start }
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
}
