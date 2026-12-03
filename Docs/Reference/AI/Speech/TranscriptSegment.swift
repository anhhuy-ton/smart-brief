import Foundation

nonisolated struct TranscriptSegment: Sendable, Codable, Hashable {
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}
