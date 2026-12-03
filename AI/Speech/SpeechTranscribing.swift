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
}
