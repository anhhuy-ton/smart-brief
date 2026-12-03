import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

private final class BundleToken {}

@Suite(.serialized)
struct Phase0SpikeTests {
    private let english = Locale(identifier: "en-US")
    private let vietnamese = Locale(identifier: "vi-VN")
    private let clock = ContinuousClock()

    @Test func languageSupport() async {
        let speech = WhisperKitTranscriber(modelName: WhisperKitTranscriber.recommendedModelName)
        for locale in [english, vietnamese] {
            let speechAvailability = await speech.availability(for: locale)
            let modelAvailability = await FoundationModelsProvider().availability(for: locale)
            print("[spike] \(locale.identifier) speech=\(speechAvailability) model=\(modelAvailability)")
        }
        print("[spike] recommended Whisper model: \(WhisperKitTranscriber.recommendedModelName)")
    }

    @Test(arguments: ["base", "small", WhisperKitTranscriber.recommendedModelName])
    func whisperModelComparison(modelName: String) async throws {
        let segments = try await transcribe("lecture-vi-10min", locale: vietnamese, modelName: modelName)
        print("[spike] \(modelName) first lines:\n" + segments.prefix(5).map(\.text).joined(separator: "\n"))
    }

    @Test(arguments: ["lecture-en-60min", "lecture-vi-10min"])
    func transcribeAndSummarize(fileName: String) async throws {
        let locale = fileName.contains("-vi-") ? vietnamese : english
        let segments = try await transcribe(fileName, locale: locale, modelName: WhisperKitTranscriber.recommendedModelName)
        let transcript = segments.map(\.text).joined(separator: " ")

        if #available(iOS 26.4, *) {
            let sample = String(transcript.prefix(4000))
            let realTokens = try await SystemLanguageModel.default.tokenCount(for: Prompt(sample))
            print("[spike] \(locale.identifier) characters per token: \(Double(sample.count) / Double(realTokens))")
        }

        let service = SummarizationService(provider: FoundationModelsProvider(), estimator: CharacterTokenEstimator())
        let start = clock.now
        let summary = try await service.summarize(segments, locale: locale)
        print("[spike] summary in \(clock.now - start)")
        print("[spike] \(summary.title)\n\(summary.oneLineSummary)\n" + summary.keyPoints.map { "- \($0)" }.joined(separator: "\n"))
        #expect(!summary.keyPoints.isEmpty)
    }

    @Test func quizFromText() async throws {
        let request = GenerationRequest(
            instructions: "You write multiple-choice questions that test understanding of the text.",
            prompt: "Photosynthesis turns light, water and carbon dioxide into glucose and oxygen inside chloroplasts."
        )
        let quiz = try await FoundationModelsProvider().generate(request, as: Quiz.self)
        for question in quiz.questions {
            print("[spike] \(question.prompt) -> \(question.options[question.correctOptionIndex])")
            #expect(question.options.indices.contains(question.correctOptionIndex))
        }
    }

    private func transcribe(_ fileName: String, locale: Locale, modelName: String) async throws -> [TranscriptSegment] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: fileName, withExtension: "m4a"))
        let speech = WhisperKitTranscriber(modelName: modelName)

        let prepareStart = clock.now
        for try await progress in speech.prepareAsset(for: locale) {
            print("[spike] \(modelName) download/load \(Int(progress * 100))%")
        }
        print("[spike] \(modelName) ready in \(clock.now - prepareStart)")

        let start = clock.now
        var segments: [TranscriptSegment] = []
        for try await segment in speech.transcribe(fileAt: url, locale: locale) {
            segments.append(segment)
        }
        let characters = segments.reduce(0) { $0 + $1.text.count }
        print("[spike] \(fileName) with \(modelName): \(segments.count) segments, \(characters) characters, in \(clock.now - start)")
        return segments
    }
}
