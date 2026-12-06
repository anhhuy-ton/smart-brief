//
//  LanguageModelContractTests.swift
//  SmartBriefTests
//

import Foundation
import Testing
@testable import SmartBrief

private struct Echo: StructuredOutput, Equatable {
    let message: String
}

struct GenerationRequestTests {
    @Test func optionalSettingsDefaultToNil() {
        let request = GenerationRequest(instructions: "Be brief.", prompt: "Hello")
        #expect(request.instructions == "Be brief.")
        #expect(request.prompt == "Hello")
        #expect(request.temperature == nil)
        #expect(request.maximumResponseTokens == nil)
    }

    @Test func keepsCustomSettings() {
        let request = GenerationRequest(instructions: "", prompt: "", temperature: 0.3, maximumResponseTokens: 500)
        #expect(request.temperature == 0.3)
        #expect(request.maximumResponseTokens == 500)
    }
}

struct LanguageModelProvidingTests {
    private let request = GenerationRequest(instructions: "", prompt: "")

    @Test func streamsTextSnapshots() async throws {
        let provider: any LanguageModelProviding = FakeLanguageModelProvider()
        var snapshots: [String] = []
        for try await snapshot in provider.streamText(request) {
            snapshots.append(snapshot)
        }
        #expect(snapshots == ["Plants", "Plants use light."])
    }

    @Test func generatesTypedOutput() async throws {
        var fake = FakeLanguageModelProvider()
        fake.outputs[String(describing: Echo.self)] = Echo(message: "hi")
        let provider: any LanguageModelProviding = fake
        let output = try await provider.generate(request, as: Echo.self)
        #expect(output == Echo(message: "hi"))
    }

    @Test func throwsForUnknownOutputType() async {
        let provider: any LanguageModelProviding = FakeLanguageModelProvider()
        await #expect(throws: AIError.self) {
            try await provider.generate(request, as: Echo.self)
        }
    }

    @Test func reportsCapabilities() {
        let provider: any LanguageModelProviding = FakeLanguageModelProvider()
        #expect(provider.capabilities.contextWindowTokens == 4096)
        #expect(provider.capabilities.isOnDevice)
    }
}

struct ChunkBudgetTests {
    private let capabilities = ModelCapabilities(contextWindowTokens: 4096, isOnDevice: true)

    @Test func leavesRoomForInstructionsResponseAndMargin() {
        #expect(ChunkBudget.tokens(for: capabilities) == 4096 - 300 - 800 - 300)
    }

    @Test func usesCustomReservations() {
        let budget = ChunkBudget.tokens(for: capabilities, instructionTokens: 100, responseTokens: 400, safetyMargin: 96)
        #expect(budget == 3500)
    }

    @Test func biggerWindowGivesBiggerBudget() {
        let cloud = ModelCapabilities(contextWindowTokens: 128_000, isOnDevice: false)
        #expect(ChunkBudget.tokens(for: cloud) > ChunkBudget.tokens(for: capabilities))
    }

    @Test func chunkerRespectsBudgetFromCapabilities() {
        let estimator = CharacterTokenEstimator()
        let budget = ChunkBudget.tokens(for: capabilities)
        let segments = (0..<200).map {
            TranscriptSegment(text: String(repeating: "word ", count: 40), start: Double($0), end: Double($0 + 1))
        }
        let chunks = TranscriptChunker(tokenBudget: budget, estimator: estimator).chunks(from: segments)
        #expect(chunks.count > 1)
        #expect(chunks.allSatisfy { estimator.estimatedTokens(in: $0.text) <= budget })
    }
}
