//
//  Phase0SpikeTests.swift
//  SmartBriefTests
//
//  Measurements for Docs/spikes.md, not real tests. They print `[spike]` lines.
//  The heavy ones run only on a real iPhone: they download Whisper models
//  (hundreds of MB) and take many minutes.
//

import Darwin
import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

private final class SpikeBundleToken {}

/// The lectures are not in the repository; add your own to SmartBriefTests to run these.
private let hasLectures = ["lecture-en-60min", "lecture-vi-10min"].allSatisfy {
    Bundle(for: SpikeBundleToken.self).url(forResource: $0, withExtension: "m4a") != nil
}

#if targetEnvironment(simulator)
private let runsOnDevice = false
#else
private let runsOnDevice = true
#endif

@Suite(.serialized)
struct Phase0SpikeTests {
    private let english = Locale(identifier: "en-US")
    private let vietnamese = Locale(identifier: "vi-VN")
    private let clock = ContinuousClock()

    // MARK: - Cheap: runs anywhere

    @Test func languageSupport() async {
        let speech = WhisperKitTranscriber(modelName: WhisperKitTranscriber.recommendedModelName)
        let provider = FoundationModelsProvider()
        for locale in [english, vietnamese] {
            let speechAvailability = await speech.availability(for: locale)
            let modelAvailability = await provider.availability(for: locale)
            print("[spike] \(locale.identifier) speech=\(speechAvailability) model=\(modelAvailability)")
        }
        print("[spike] recommended Whisper model: \(WhisperKitTranscriber.recommendedModelName)")
        print("[spike] context window: \(provider.capabilities.contextWindowTokens) tokens, chunk budget: \(ChunkBudget.tokens(for: provider.capabilities)) tokens")
    }

    // MARK: - Heavy: real iPhone only

    @Test(
        .enabled(if: runsOnDevice, "Downloads Whisper models; run on an iPhone"),
        .enabled(if: hasLectures, "Needs the lecture files"),
        arguments: ["base", "small", WhisperKitTranscriber.recommendedModelName]
    )
    func whisperModelComparison(modelName: String) async throws {
        let segments = try await transcribe("lecture-vi-10min", locale: vietnamese, modelName: modelName)
        print("[spike] \(modelName) first lines:\n" + segments.prefix(5).map(\.text).joined(separator: "\n"))
    }

    @Test(
        .enabled(if: runsOnDevice, "Transcribes up to 60 minutes; run on an iPhone"),
        .enabled(if: hasLectures, "Needs the lecture files"),
        .enabled(if: SystemLanguageModel.default.isAvailable, "Needs Apple Intelligence"),
        arguments: ["lecture-en-60min", "lecture-vi-10min"]
    )
    func transcribeAndSummarize(fileName: String) async throws {
        let locale = fileName.contains("-vi-") ? vietnamese : english
        let segments = try await transcribe(fileName, locale: locale, modelName: WhisperKitTranscriber.recommendedModelName)
        let transcript = segments.map(\.text).joined(separator: " ")

        if #available(iOS 26.4, *) {
            let sample = String(transcript.prefix(4000))
            let realTokens = try await SystemLanguageModel.default.tokenCount(for: Prompt(sample))
            print("[spike] \(locale.identifier) characters per token: \(Double(sample.count) / Double(realTokens))")
        }

        let provider = FoundationModelsProvider()
        let estimator = CharacterTokenEstimator()
        let chunks = TranscriptChunker(tokenBudget: ChunkBudget.tokens(for: provider.capabilities), estimator: estimator)
            .chunks(from: segments)
        print("[spike] \(fileName): \(chunks.count) chunks")

        let service = SummarizationService(provider: provider, estimator: estimator)
        let start = clock.now
        let summary = try await service.summarize(segments, locale: locale)
        print("[spike] summary in \(clock.now - start), memory \(memoryFootprintMB()) MB")
        print("[spike] \(summary.title)\n\(summary.sentence)\n" + summary.points.map { "- \($0.title): \($0.detail)" }.joined(separator: "\n"))
        #expect(!summary.points.isEmpty)
    }

    // MARK: - Helpers

    private func transcribe(_ fileName: String, locale: Locale, modelName: String) async throws -> [TranscriptSegment] {
        let url = try #require(Bundle(for: SpikeBundleToken.self).url(forResource: fileName, withExtension: "m4a"))
        let speech = WhisperKitTranscriber(modelName: modelName)

        let prepareStart = clock.now
        var lastPrinted = -1
        for try await progress in speech.prepareAsset(for: locale) {
            let percent = Int(progress * 100)
            if percent / 10 != lastPrinted / 10 {
                print("[spike] \(modelName) download/load \(percent)%")
                lastPrinted = percent
            }
        }
        print("[spike] \(modelName) ready in \(clock.now - prepareStart)")

        let start = clock.now
        var segments: [TranscriptSegment] = []
        for try await segment in speech.transcribe(fileAt: url, locale: locale) {
            segments.append(segment)
        }
        let characters = segments.reduce(0) { $0 + $1.text.count }
        print("[spike] \(fileName) with \(modelName): \(segments.count) segments, \(characters) characters, in \(clock.now - start), memory \(memoryFootprintMB()) MB")
        return segments
    }

    /// Current memory footprint (what iOS uses to decide when to kill the app).
    private func memoryFootprintMB() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint / 1_048_576) : -1
    }
}
