import Foundation

nonisolated struct FakeSpeechTranscriber: SpeechTranscribing {
    let engine = SpeechEngine.whisperKit
    var segments: [TranscriptSegment] = [
        TranscriptSegment(text: "Welcome to the lecture on photosynthesis.", start: 0, end: 3),
        TranscriptSegment(text: "Plants turn light into chemical energy.", start: 3, end: 7),
    ]

    func availability(for locale: Locale) async -> ProviderAvailability { .available }

    func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield(1)
            continuation.finish()
        }
    }

    func transcribe(fileAt url: URL, locale: Locale) -> AsyncThrowingStream<TranscriptSegment, Error> {
        AsyncThrowingStream { [segments] continuation in
            segments.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
}
