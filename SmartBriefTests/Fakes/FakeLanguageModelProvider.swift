//
//  FakeLanguageModelProvider.swift
//  SmartBriefTests
//

import Foundation
@testable import SmartBrief

struct FakeLanguageModelProvider: LanguageModelProviding {
    var capabilities = ModelCapabilities(contextWindowTokens: 4096, isOnDevice: true)
    var textSnapshots = ["Plants", "Plants use light."]
    var outputs: [String: any StructuredOutput] = [:]

    func availability(for locale: Locale) async -> ProviderAvailability {
        .available
    }

    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { [textSnapshots] continuation in
            textSnapshots.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }

    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output {
        guard let output = outputs[String(describing: Output.self)] as? Output else {
            throw AIError.unsupportedOutputType
        }
        return output
    }
}
