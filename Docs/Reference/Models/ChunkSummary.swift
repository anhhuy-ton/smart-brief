import Foundation

nonisolated struct ChunkSummary: StructuredOutput, Hashable {
    let keyPoints: [String]
    let keyTerms: [String]
}
