//
//  SpeechTranscribing.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation

nonisolated protocol SpeechTranscribing: Sendable {
    
    var engine: SpeechEngine { get }
    
    func availability(for locale: Locale) async -> ProviderAvailability
    
    func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error>
    
    func transcribe(fileAt url: URL, locale: Locale) -> AsyncThrowingStream<TranscriptSegment, Error>

    /// Quick text for a few seconds of 16 kHz mono audio, for live text. Never downloads a model.
    func transcribe(samples: [Float], locale: Locale) async throws -> String

    /// Frees the memory of a loaded model, after any running work. It loads again when needed.
    func unloadModel() async

    /// Deletes every downloaded model. `availability(for:)` reports `.needsDownload` afterwards.
    func removeDownloadedModels() async throws
}
