import Foundation

nonisolated struct TranscriptChunk: Sendable, Hashable {
    let index: Int
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}
