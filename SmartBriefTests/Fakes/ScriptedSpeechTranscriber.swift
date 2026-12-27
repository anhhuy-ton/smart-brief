//
//  ScriptedSpeechTranscriber.swift
//  SmartBriefTests
//
//  A SpeechTranscribing fake that yields fixed segments, then either
//  finishes, throws, or hangs until it is cancelled.
//

import Foundation
import os
@testable import SmartBrief

nonisolated struct ScriptedSpeechTranscriber: SpeechTranscribing {
    enum Ending: Sendable {
        case finish
        case fail(AIError)
        case hang
    }

    let engine = SpeechEngine.whisperKit
    var segments: [TranscriptSegment]
    var ending: Ending = .finish
    /// What `availability(for:)` reports. `.needsDownload` makes `prepareAsset` report 0.5 then 1.
    var modelAvailability: ProviderAvailability = .available

    static let sample = ScriptedSpeechTranscriber(segments: [
        TranscriptSegment(text: "Xin chào.", start: 0, end: 3),
        TranscriptSegment(text: "Hôm nay học quang hợp.", start: 3, end: 7),
        TranscriptSegment(text: "Hết.", start: 7, end: 10.5),
    ])

    func availability(for locale: Locale) async -> ProviderAvailability { modelAvailability }

    func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield(0.5)
            continuation.yield(1)
            continuation.finish()
        }
    }

    /// Counts deletions, so tests can tell whether one was allowed.
    var removals = OSAllocatedUnfairLock(initialState: 0)

    func unloadModel() async {}

    static let model = SpeechModel(
        id: "openai_whisper-tiny", name: "Whisper Tiny", state: .active, isEnglishOnly: false, folder: nil, downloadedAt: nil
    )

    func models() async -> [SpeechModel] { [Self.model] }

    func removeModel(_ model: SpeechModel) async throws { removals.withLock { $0 += 1 } }

    func transcribe(samples: [Float], locale: Locale) async throws -> String {
        segments.first?.text ?? ""
    }

    func transcribe(fileAt url: URL, locale: Locale) -> AsyncThrowingStream<TranscriptSegment, Error> {
        AsyncThrowingStream { [segments, ending] continuation in
            let task = Task {
                for segment in segments {
                    continuation.yield(segment)
                }
                switch ending {
                case .finish:
                    continuation.finish()
                case .fail(let error):
                    continuation.finish(throwing: error)
                case .hang:
                    try? await Task.sleep(for: .seconds(60))
                    continuation.finish()
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
