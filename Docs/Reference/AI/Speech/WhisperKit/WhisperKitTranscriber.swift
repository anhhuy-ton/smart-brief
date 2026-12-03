import Foundation
@preconcurrency import WhisperKit

actor WhisperKitTranscriber: SpeechTranscribing {
    nonisolated let engine = SpeechEngine.whisperKit

    private let modelName: String
    private let modelsDirectory: URL
    private let defaults: UserDefaults
    private var pipeline: WhisperKit?

    init(
        modelName: String,
        modelsDirectory: URL = .applicationSupportDirectory.appending(path: "WhisperModels", directoryHint: .isDirectory),
        defaults: UserDefaults = .standard
    ) {
        self.modelName = modelName
        self.modelsDirectory = modelsDirectory
        self.defaults = defaults
    }

    static var recommendedModelName: String {
        WhisperKit.recommendedModels().default
    }

    func availability(for locale: Locale) async -> ProviderAvailability {
        guard languageCode(for: locale) != nil else { return .unavailable(.unsupportedLocale) }
        return downloadedModelFolder() == nil ? .needsDownload : .available
    }

    nonisolated func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.downloadAndLoad { continuation.yield($0) }
                    continuation.yield(1)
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

    private func transcribeFile(at url: URL, locale: Locale) async throws -> [TranscriptSegment] {
        guard let language = languageCode(for: locale) else { throw AIError.unsupportedLocale }
        guard let folder = downloadedModelFolder() else { throw AIError.unavailable(.modelNotReady) }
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

    private func downloadAndLoad(reportProgress: @escaping @Sendable (Double) -> Void) async throws {
        let folder: URL
        if let downloaded = downloadedModelFolder() {
            folder = downloaded
        } else {
            folder = try await WhisperKit.download(variant: modelName, downloadBase: modelsDirectory) { progress in
                reportProgress(progress.fractionCompleted * 0.9)
            }
            defaults.set(folder, forKey: storageKey)
        }
        _ = try await loadedPipeline(from: folder)
    }

    private func loadedPipeline(from folder: URL) async throws -> WhisperKit {
        if let pipeline { return pipeline }
        let config = WhisperKitConfig(
            model: modelName,
            modelFolder: folder.path,
            verbose: false,
            prewarm: true,
            load: true,
            download: false
        )
        let loaded = try await WhisperKit(config)
        pipeline = loaded
        return loaded
    }

    private func downloadedModelFolder() -> URL? {
        guard let folder = defaults.url(forKey: storageKey),
              FileManager.default.fileExists(atPath: folder.path) else { return nil }
        return folder
    }

    private func languageCode(for locale: Locale) -> String? {
        guard let code = locale.language.languageCode?.identifier,
              Constants.languageCodes.contains(code) else { return nil }
        let isEnglishOnlyModel = modelName.hasSuffix(".en")
        return isEnglishOnlyModel && code != "en" ? nil : code
    }

    private var storageKey: String {
        "whisperkit.modelFolder.\(modelName)"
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
