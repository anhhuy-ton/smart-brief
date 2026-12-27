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
        let provider = RecordingLanguageModelProvider(briefSummary: BriefSummary(
            title: "Photosynthesis",
            oneLineSummary: "How plants eat light.",
            keyPoints: [SummaryPoint(title: "Light", detail: "It is food.")]
        ))
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        let summary = try await service.summarize(segments(count: 2, length: 10), locale: english)

        #expect(summary == LectureSummary(
            title: "Photosynthesis",
            sentence: "How plants eat light.",
            points: [KeyPoint(title: "Light", detail: "It is food.", start: nil)],
            isPartial: false
        ))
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

    @Test func limitsTheLengthOfEveryAnswer() async throws {
        let provider = RecordingLanguageModelProvider()
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        _ = try await service.summarize(segments(count: 1, length: 10), locale: vietnamese)

        #expect(provider.requests.allSatisfy { $0.maximumResponseTokens != nil })
    }

    @Test func usesSmallerPartsWhenTheModelRunsOutOfRoom() async throws {
        let provider = RecordingLanguageModelProvider(contextWindowTokens: 2600, errors: [.contextWindowExceeded])
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)

        _ = try await service.summarize(segments(count: 24, length: 500), locale: english)

        // One failed part of 1,000 characters, then 24 parts of 500 and the final summary.
        #expect(provider.requests.count == 26)
    }

    @Test func splitsALectureThatWouldFitInOnePart() async throws {
        let provider = RecordingLanguageModelProvider(contextWindowTokens: 8000)
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)
        _ = try await service.summarize(segments(count: 20, length: 100), locale: english)
        // Four even parts and the final summary.
        #expect(provider.requests.count == 5)
    }

    @Test func keepsTheNumberOfPartsDownInALongLecture() async throws {
        let provider = RecordingLanguageModelProvider(contextWindowTokens: 8000)
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)
        _ = try await service.summarize(segments(count: 400, length: 100), locale: english)
        #expect(provider.requests.count == 9)
    }

    @Test func asksNothingWhileTheModelIsStillLoading() async {
        let provider = RecordingLanguageModelProvider(contextWindowTokens: 0)
        await #expect(throws: AIError.self) {
            try await SummarizationService(provider: provider, estimator: oneCharacterPerToken)
                .summarize(segments(count: 3, length: 10), locale: english)
        }
        #expect(provider.requests.isEmpty)
    }

    @Test func triesAnUnreadableAnswerOnceMore() async throws {
        let provider = RecordingLanguageModelProvider(errors: [.invalidOutput])
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)
        _ = try await service.summarize(segments(count: 1, length: 10), locale: english)
        #expect(provider.requests.count == 3)

        let broken = RecordingLanguageModelProvider(errors: [.invalidOutput, .invalidOutput])
        await #expect(throws: AIError.self) {
            try await SummarizationService(provider: broken, estimator: oneCharacterPerToken)
                .summarize(segments(count: 1, length: 10), locale: english)
        }
    }

    @Test func triesARefusedPartAgainInHalves() async throws {
        let provider = RecordingLanguageModelProvider(contextWindowTokens: 1500, errors: [.contentBlocked])
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)
        let summary = try await service.summarize(segments(count: 10, length: 50), locale: english)
        #expect(provider.requests.count == 8)
        #expect(!summary.isPartial)
    }

    @Test func leavesOutARefusedHalfAndSaysSo() async throws {
        let provider = RecordingLanguageModelProvider(contextWindowTokens: 1500, errors: [.contentBlocked, .contentBlocked])
        let service = SummarizationService(provider: provider, estimator: oneCharacterPerToken)
        let summary = try await service.summarize(segments(count: 10, length: 50), locale: english)
        #expect(summary.isPartial)
    }

    @Test func failsWhenEveryPartIsRefused() async {
        let provider = RecordingLanguageModelProvider(errors: [.contentBlocked])
        await #expect(throws: AIError.self) {
            try await SummarizationService(provider: provider, estimator: oneCharacterPerToken)
                .summarize(segments(count: 1, length: 10), locale: english)
        }
    }

    @Test func ordersPointsByWhenTheyWereSaid() async throws {
        let transcript = [
            TranscriptSegment(text: "Stomata open and carbon dioxide enters.", start: 10, end: 15),
            TranscriptSegment(text: "Chlorophyll absorbs sunlight.", start: 300, end: 305),
        ]
        let provider = RecordingLanguageModelProvider(briefSummary: BriefSummary(title: "T", oneLineSummary: "S", keyPoints: [
            SummaryPoint(title: "Chlorophyll", detail: "Absorbs sunlight."),
            SummaryPoint(title: "Stomata", detail: "Carbon dioxide enters."),
        ]))
        let summary = try await SummarizationService(provider: provider, estimator: oneCharacterPerToken)
            .summarize(transcript, locale: english)
        #expect(summary.points.map(\.title) == ["Stomata", "Chlorophyll"])
        #expect(summary.points.map(\.start) == [10, 300])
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

        print("[fm] \(summary.title) — \(summary.sentence)")
        summary.points.forEach { print("[fm] - \($0.title): \($0.detail)") }
        #expect(!summary.title.isEmpty)
        #expect(!summary.points.isEmpty)
    }
}
