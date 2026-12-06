//
//  ImportService.swift
//  SmartBrief
//
//  Turns an imported file into a saved, transcribed Brief:
//  extract audio → create Brief → transcribe → save segments → ready or failed.
//

import Foundation
import SwiftData

@MainActor
final class ImportService {
    private let extractor: AudioExtractor
    private let transcriber: any SpeechTranscribing
    private let context: ModelContext

    init(extractor: AudioExtractor, transcriber: any SpeechTranscribing, context: ModelContext) {
        self.extractor = extractor
        self.transcriber = transcriber
        self.context = context
    }

    /// If the file cannot be read, no Brief is created and the error is thrown.
    /// If transcription fails or is cancelled, the Brief is saved as `failed` and the error is thrown.
    @discardableResult
    func importMedia(
        at url: URL,
        title: String,
        source: BriefSource,
        locale: Locale,
        onProgress: (Double) -> Void = { _ in }
    ) async throws -> Brief {
        let audio = try await extractor.importMedia(at: url)

        let brief = Brief(title: title, source: source, locale: locale, duration: audio.duration)
        brief.audioFileName = audio.fileName
        context.insert(brief)

        try await transcribe(brief, onProgress: onProgress)
        return brief
    }

    /// Runs transcription again on a Brief's saved audio, replacing any old segments.
    func retry(_ brief: Brief, onProgress: (Double) -> Void = { _ in }) async throws {
        brief.resetForRetry()
        try await transcribe(brief, onProgress: onProgress)
    }

    private func transcribe(_ brief: Brief, onProgress: (Double) -> Void) async throws {
        brief.status = .transcribing
        try context.save()

        do {
            guard let audioURL = brief.audioURL(in: extractor.audioDirectory) else {
                throw AIError.engineFailure(message: "The audio file is missing")
            }
            onProgress(0)
            for try await segment in transcriber.transcribe(fileAt: audioURL, locale: brief.locale) {
                brief.append(segment)
                if brief.duration > 0 {
                    onProgress(min(segment.end / brief.duration, 1))
                }
            }
            // A cancelled task ends the stream without an error, so check here.
            try Task.checkCancellation()
            guard !brief.segments.isEmpty else {
                throw AIError.emptyTranscript
            }

            brief.status = .ready
            try context.save()
            onProgress(1)
        } catch {
            brief.markFailed(Self.failureMessage(for: error))
            try? context.save()
            throw error
        }
    }

    private static func failureMessage(for error: any Error) -> String {
        if error is CancellationError {
            return "Cancelled"
        }
        guard let aiError = error as? AIError else {
            return error.localizedDescription
        }
        switch aiError {
        case .unavailable(reason: .modelNotReady):
            return "Speech model not downloaded"
        case .unsupportedLocale, .unavailable(reason: .unsupportedLocale):
            return "Language not supported"
        case .unavailable(reason: .unsupportedDevice):
            return "This device is not supported"
        case .emptyTranscript:
            return "No speech found"
        case .engineFailure(let message):
            return message
        default:
            return "Transcription failed"
        }
    }
}
