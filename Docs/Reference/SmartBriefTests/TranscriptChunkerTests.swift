import Foundation
import Testing
@testable import SmartBrief

struct TranscriptChunkerTests {
    private let estimator = CharacterTokenEstimator(charactersPerToken: 1)

    @Test func keepsEachChunkWithinBudget() {
        let segments = (0..<10).map { TranscriptSegment(text: String(repeating: "a", count: 30), start: Double($0), end: Double($0 + 1)) }
        let chunks = TranscriptChunker(tokenBudget: 100, estimator: estimator).chunks(from: segments)
        #expect(chunks.count == 4)
        #expect(chunks.allSatisfy { estimator.estimatedTokens(in: $0.text) <= 100 })
    }

    @Test func keepsStartAndEndTimes() throws {
        let segments = [
            TranscriptSegment(text: "First.", start: 0, end: 2),
            TranscriptSegment(text: "Second.", start: 2, end: 5),
        ]
        let chunk = try #require(TranscriptChunker(tokenBudget: 100, estimator: estimator).chunks(from: segments).first)
        #expect(chunk.start == 0)
        #expect(chunk.end == 5)
    }

    @Test func splitsOversizedSegmentIntoSentences() {
        let text = "One short sentence. Another short sentence. A third short sentence."
        let segment = TranscriptSegment(text: text, start: 0, end: 30)
        let chunks = TranscriptChunker(tokenBudget: 25, estimator: estimator).chunks(from: [segment])
        #expect(chunks.count == 3)
        #expect(chunks.first?.start == 0)
        #expect(chunks.last?.end == 30)
    }
}
