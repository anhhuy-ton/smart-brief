//
//  FoundationModelsProviderTests.swift
//  SmartBriefTests
//

import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

private struct NoSchemaOutput: StructuredOutput {
    let value: String
}

private let modelIsAvailable = SystemLanguageModel.default.isAvailable

struct FoundationModelsProviderTests {
    private let provider = FoundationModelsProvider()
    private let context = LanguageModelSession.GenerationError.Context(debugDescription: "test")

    @Test func reportsOnDeviceContextWindow() {
        #expect(provider.capabilities.contextWindowTokens == SystemLanguageModel.default.contextSize)
        #expect(provider.capabilities.isOnDevice)
    }

    @Test func mapsContextWindowError() {
        let error = FoundationModelsProvider.aiError(from: LanguageModelSession.GenerationError.exceededContextWindowSize(context))
        guard case .contextWindowExceeded = error else {
            Issue.record("Expected contextWindowExceeded, got \(error)")
            return
        }
    }

    @Test func mapsGuardrailError() {
        let error = FoundationModelsProvider.aiError(from: LanguageModelSession.GenerationError.guardrailViolation(context))
        guard case .contentBlocked = error else {
            Issue.record("Expected contentBlocked, got \(error)")
            return
        }
    }

    @Test func mapsUnsupportedLanguageError() {
        let error = FoundationModelsProvider.aiError(from: LanguageModelSession.GenerationError.unsupportedLanguageOrLocale(context))
        guard case .unsupportedLocale = error else {
            Issue.record("Expected unsupportedLocale, got \(error)")
            return
        }
    }

    @Test func mapsUnknownErrorToEngineFailure() {
        let error = FoundationModelsProvider.aiError(from: URLError(.badURL))
        guard case .engineFailure = error else {
            Issue.record("Expected engineFailure, got \(error)")
            return
        }
    }

    @Test func rejectsOutputWithoutSchema() async {
        let request = GenerationRequest(instructions: "", prompt: "Hello")
        do {
            _ = try await provider.generate(request, as: NoSchemaOutput.self)
            Issue.record("Expected unsupportedOutputType")
        } catch AIError.unsupportedOutputType {
        } catch {
            Issue.record("Expected unsupportedOutputType, got \(error)")
        }
    }

    @Test(.enabled(if: modelIsAvailable, "Needs Apple Intelligence on this device or Mac"))
    func englishIsAvailable() async {
        #expect(await provider.availability(for: Locale(identifier: "en-US")) == .available)
    }

    @Test(.enabled(if: modelIsAvailable, "Needs Apple Intelligence on this device or Mac"))
    func streamsGrowingText() async throws {
        let request = GenerationRequest(
            instructions: "Answer in one short sentence.",
            prompt: "What do plants need for photosynthesis?",
            temperature: 0
        )
        var snapshots: [String] = []
        for try await snapshot in provider.streamText(request) {
            snapshots.append(snapshot)
        }
        print("[fm] \(snapshots.last ?? "")")
        #expect(!snapshots.isEmpty)
        #expect(snapshots.last?.isEmpty == false)
        #expect(zip(snapshots, snapshots.dropFirst()).allSatisfy { $1.count >= $0.count })
    }
}
