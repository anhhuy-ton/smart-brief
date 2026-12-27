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

    /// The model that makes the transcripts comes first, even before it is downloaded.
    func models() async -> [SpeechModel]

    /// Deletes one model from the device. The active one is downloaded again when needed.
    func removeModel(_ model: SpeechModel) async throws
}
