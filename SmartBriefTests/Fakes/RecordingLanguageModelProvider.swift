//
//  RecordingLanguageModelProvider.swift
//  SmartBriefTests
//

import Foundation
import Synchronization
@testable import SmartBrief

final class RecordingLanguageModelProvider: LanguageModelProviding {
    let capabilities: ModelCapabilities
    private let recorded = Mutex<[GenerationRequest]>([])
    private let chunkSummary: ChunkSummary
    private let briefSummary: BriefSummary

    init(
        contextWindowTokens: Int = 4096,
        chunkSummary: ChunkSummary = ChunkSummary(keyPoints: ["A point"], keyTerms: ["A term"]),
        briefSummary: BriefSummary = BriefSummary(title: "Title", oneLineSummary: "One line.", keyPoints: ["A point"])
    ) {
        self.capabilities = ModelCapabilities(contextWindowTokens: contextWindowTokens, isOnDevice: true)
        self.chunkSummary = chunkSummary
        self.briefSummary = briefSummary
    }

    var requests: [GenerationRequest] {
        recorded.withLock { $0 }
    }

    func availability(for locale: Locale) async -> ProviderAvailability {
        .available
    }

    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish() }
    }

    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output {
        recorded.withLock { $0.append(request) }
        if let output = chunkSummary as? Output { return output }
        if let output = briefSummary as? Output { return output }
        throw AIError.unsupportedOutputType
    }
}
