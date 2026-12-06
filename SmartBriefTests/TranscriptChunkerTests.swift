//
//  TranscriptChunkerTests.swift
//  SmartBriefTests
//

import Foundation
import Testing
@testable import SmartBrief

struct CharacterTokenEstimatorTests {
    @Test func roundsUpToWholeTokens() {
        let estimator = CharacterTokenEstimator(charactersPerToken: 3)
        #expect(estimator.estimatedTokens(in: "") == 0)
        #expect(estimator.estimatedTokens(in: "abc") == 1)
        #expect(estimator.estimatedTokens(in: "abcd") == 2)
    }

    @Test func defaultsToThreeCharactersPerToken() {
        #expect(CharacterTokenEstimator().estimatedTokens(in: "abcdef") == 2)
    }
}

struct TranscriptChunkerTests {
    private let estimator = CharacterTokenEstimator(charactersPerToken: 1)

    @Test func returnsNoChunksForNoSegments() {
        let chunks = TranscriptChunker(tokenBudget: 100, estimator: estimator).chunks(from: [])
        #expect(chunks.isEmpty)
    }

    @Test func keepsEachChunkWithinBudget() {
        let segments = (0..<10).map {
            TranscriptSegment(text: String(repeating: "a", count: 30), start: Double($0), end: Double($0 + 1))
        }
        let chunks = TranscriptChunker(tokenBudget: 100, estimator: estimator).chunks(from: segments)
        #expect(chunks.count == 4)
        #expect(chunks.allSatisfy { estimator.estimatedTokens(in: $0.text) <= 100 })
    }

    @Test func numbersChunksInOrder() {
        let segments = (0..<10).map {
            TranscriptSegment(text: String(repeating: "a", count: 30), start: Double($0), end: Double($0 + 1))
        }
        let chunks = TranscriptChunker(tokenBudget: 100, estimator: estimator).chunks(from: segments)
        #expect(chunks.map(\.index) == [0, 1, 2, 3])
    }

    @Test func joinsSegmentTextWithSpaces() throws {
        let segments = [
            TranscriptSegment(text: "First.", start: 0, end: 2),
            TranscriptSegment(text: "Second.", start: 2, end: 5),
        ]
        let chunk = try #require(TranscriptChunker(tokenBudget: 100, estimator: estimator).chunks(from: segments).first)
        #expect(chunk.text == "First. Second.")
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

    @Test func splitsVietnameseSentences() {
        let text = "Quang hợp là quá trình của cây. Nó diễn ra trong lục lạp. Lá cây chứa nhiều lục lạp."
        let segment = TranscriptSegment(text: text, start: 0, end: 9)
        let chunks = TranscriptChunker(tokenBudget: 35, estimator: estimator).chunks(from: [segment])
        #expect(chunks.count == 3)
    }
}
