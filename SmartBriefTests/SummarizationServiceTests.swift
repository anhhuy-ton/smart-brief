//
//  SummarizationServiceTests.swift
//  SmartBriefTests
//

import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

private let modelIsAvailable = SystemLanguageModel.default.isAvailable

struct SummarizationServiceTests {
    private let english = Locale(identifier: "en-US")
    private let vietnamese = Locale(identifier: "vi-VN")
    private let oneCharacterPerToken = CharacterTokenEstimator(charactersPerToken: 1)

    private func segments(count: Int, length: Int) -> [TranscriptSegment] {
        (0..<count).map {
            TranscriptSegment(text: String(repeating: "a", count: length), start: Double($0), end: Double($0 + 1))
        }
    }

    @Test func summarizesEachChunkThenCombines() async throws {
        let provider = RecordingLanguageModelProvider(contextWindowTokens: 1500)
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        _ = try await service.summarize(segments(count: 10, length: 50), locale: english)

        #expect(provider.requests.count == 6)
    }

    @Test func returnsTheCombinedSummary() async throws {
        let expected = BriefSummary(title: "Photosynthesis", oneLineSummary: "How plants eat light.", keyPoints: ["Light"])
        let provider = RecordingLanguageModelProvider(briefSummary: expected)
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        let summary = try await service.summarize(segments(count: 2, length: 10), locale: english)

        #expect(summary == expected)
    }

    @Test func sendsChunkTextToTheModel() async throws {
        let provider = RecordingLanguageModelProvider()
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)
        let segment = TranscriptSegment(text: "Chlorophyll absorbs sunlight.", start: 0, end: 3)

        _ = try await service.summarize([segment], locale: english)

        #expect(provider.requests.first?.prompt.contains("Chlorophyll absorbs sunlight.") == true)
    }

    @Test func sendsChunkKeyPointsToTheFinalStep() async throws {
        let chunk = ChunkSummary(keyPoints: ["Stomata let carbon dioxide in"], keyTerms: [])
        let provider = RecordingLanguageModelProvider(chunkSummary: chunk)
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        _ = try await service.summarize(segments(count: 1, length: 10), locale: english)

        #expect(provider.requests.last?.prompt.contains("Stomata let carbon dioxide in") == true)
    }

    @Test func asksForEnglishOutput() async throws {
        let provider = RecordingLanguageModelProvider()
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        _ = try await service.summarize(segments(count: 1, length: 10), locale: english)

        #expect(provider.requests.allSatisfy { $0.instructions.contains("Write in English.") })
    }

    @Test func asksForVietnameseOutput() async throws {
        let provider = RecordingLanguageModelProvider()
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        _ = try await service.summarize(segments(count: 1, length: 10), locale: vietnamese)

        #expect(provider.requests.allSatisfy { $0.instructions.contains("Write in Vietnamese.") })
    }

    @Test func throwsForEmptyTranscript() async {
        let provider = RecordingLanguageModelProvider()
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        await #expect(throws: AIError.self) {
            try await service.summarize([], locale: english)
        }
        #expect(provider.requests.isEmpty)
    }

    @Test(.enabled(if: modelIsAvailable, "Needs Apple Intelligence on this device or Mac"))
    func summarizesWithTheRealModel() async throws {
        let lines = [
            "Today we look at photosynthesis.",
            "Plants take in carbon dioxide through small openings in their leaves called stomata.",
            "Their roots pull water from the soil.",
            "Inside the chloroplasts, chlorophyll absorbs sunlight.",
            "That energy turns water and carbon dioxide into glucose.",
            "Oxygen is released as a by-product, which is the oxygen we breathe.",
        ]
        let transcript = lines.enumerated().map {
            TranscriptSegment(text: $1, start: Double($0 * 5), end: Double($0 * 5 + 5))
        }
        let service = SummarizationService(provider: FoundationModelsProvider(), estimator: CharacterTokenEstimator())

        let summary = try await service.summarize(transcript, locale: english)

        print("[fm] \(summary.title) — \(summary.oneLineSummary)")
        summary.keyPoints.forEach { print("[fm] - \($0)") }
        #expect(!summary.title.isEmpty)
        #expect(!summary.keyPoints.isEmpty)
    }
}
