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
    let extractor: AudioExtractor
    private let transcriber: any SpeechTranscribing
    private let context: ModelContext

    init(extractor: AudioExtractor, transcriber: any SpeechTranscribing, context: ModelContext) {
        self.extractor = extractor
        self.transcriber = transcriber
        self.context = context
    }

    /// If the file cannot be read, no Brief is created and the error is thrown.
    /// If transcription fails or is cancelled, the Brief is saved as `failed` and the error is thrown.
    /// `onCreated` runs once, right after the audio is extracted and the Brief exists,
    /// before any progress is reported.
    @discardableResult
    func importMedia(
        at url: URL,
        title: String,
        source: BriefSource,
        locale: Locale,
        onCreated: (Brief) -> Void = { _ in },
        onProgress: (Double) -> Void = { _ in }
    ) async throws -> Brief {
        let audio = try await extractor.importMedia(at: url)

        let brief = Brief(title: title, source: source, locale: locale, duration: audio.duration)
        brief.audioFileName = audio.fileName
        context.insert(brief)
        onCreated(brief)

        try await transcribe(brief, onProgress: onProgress)
        return brief
    }

    /// Runs transcription again on a Brief's saved audio, replacing any old segments.
    func retry(_ brief: Brief, onProgress: (Double) -> Void = { _ in }) async throws {
        brief.resetForRetry()
        try await transcribe(brief, onProgress: onProgress)
    }

    /// Marks imports that were cut off when the app closed as failed, so they can be tried again.
    /// Call at launch, before any import runs.
    func failInterruptedImports() throws {
        let importing = BriefStatus.importing.rawValue
        let transcribing = BriefStatus.transcribing.rawValue
        let interrupted = try context.fetch(FetchDescriptor<Brief>(
            predicate: #Predicate { $0.statusRaw == importing || $0.statusRaw == transcribing }
        ))
        guard !interrupted.isEmpty else { return }
        interrupted.forEach { $0.markFailed(.cancelled) }
        try context.save()
    }

    /// Deletes the Brief, its segments and its audio file.
    func delete(_ brief: Brief) throws {
        if let audioURL = brief.audioURL(in: extractor.audioDirectory) {
            try? FileManager.default.removeItem(at: audioURL)
        }
        context.delete(brief)
        try context.save()
    }

    /// Deletes only the audio file; the Brief and its transcript stay.
    /// Refused before the transcript is ready, because the audio is then the only copy.
    func deleteAudio(of brief: Brief) throws {
        guard brief.status == .ready else { throw ImportServiceError.transcriptNotReady }
        guard let audioURL = brief.audioURL(in: extractor.audioDirectory) else { return }
        let fileName = brief.audioFileName
        brief.audioFileName = nil
        do {
            try context.save()
        } catch {
            brief.audioFileName = fileName
            throw error
        }
        if FileManager.default.fileExists(atPath: audioURL.path) {
            try FileManager.default.removeItem(at: audioURL)
        }
    }

    private func transcribe(_ brief: Brief, onProgress: (Double) -> Void) async throws {
        brief.status = .transcribing
        try context.save()

        do {
            guard let audioURL = brief.audioURL(in: extractor.audioDirectory) else {
                throw ImportServiceError.audioMissing
            }
            onProgress(0)
            // Engines may find segments out of order (WhisperKit runs windows in parallel),
            // so progress follows the furthest point reached and never goes back.
            var furthestEnd: TimeInterval = 0
            for try await segment in transcriber.transcribe(fileAt: audioURL, locale: brief.locale) {
                brief.append(segment)
                furthestEnd = max(furthestEnd, segment.end)
                if brief.duration > 0 {
                    onProgress(min(furthestEnd / brief.duration, 1))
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
            brief.markFailed(ImportFailure(error))
            try? context.save()
            throw error
        }
    }
}

enum ImportServiceError: Error {
    case audioMissing
    case transcriptNotReady
}
