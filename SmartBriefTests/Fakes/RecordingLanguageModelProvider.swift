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
    private let availability: ProviderAvailability
    /// Thrown one per request, before any answer.
    private let errors: Mutex<[AIError]>
    private let hangs: Bool

    init(
        contextWindowTokens: Int = 4096,
        chunkSummary: ChunkSummary = ChunkSummary(keyPoints: ["A point"], keyTerms: ["A term"]),
        briefSummary: BriefSummary = BriefSummary(title: "Title", oneLineSummary: "One line.", keyPoints: [SummaryPoint(title: "A point", detail: "Why it matters.")]),
        availability: ProviderAvailability = .available,
        errors: [AIError] = [],
        hangs: Bool = false
    ) {
        self.availability = availability
        self.errors = Mutex(errors)
        self.hangs = hangs
        self.capabilities = ModelCapabilities(contextWindowTokens: contextWindowTokens, isOnDevice: true)
        self.chunkSummary = chunkSummary
        self.briefSummary = briefSummary
    }

    var requests: [GenerationRequest] {
        recorded.withLock { $0 }
    }

    func availability(for locale: Locale) async -> ProviderAvailability {
        availability
    }

    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish() }
    }

    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output {
        recorded.withLock { $0.append(request) }
        if hangs { try await Task.sleep(for: .seconds(60)) }
        if let error = errors.withLock({ $0.isEmpty ? nil : $0.removeFirst() }) { throw error }
        if let output = chunkSummary as? Output { return output }
        if let output = briefSummary as? Output { return output }
        throw AIError.unsupportedOutputType
    }
}
