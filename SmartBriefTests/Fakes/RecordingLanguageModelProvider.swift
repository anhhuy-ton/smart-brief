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
    /// Each is handed out once, for a prompt that contains its quote. Any other prompt gets the first one left.
    private let questions: Mutex<[WrittenQuestion]>
    private let correctAnswers: Set<String>
    private let disputedAnswers: Set<String>

    init(
        contextWindowTokens: Int = 4096,
        chunkSummary: ChunkSummary = ChunkSummary(keyPoints: ["A point"], keyTerms: ["A term"]),
        briefSummary: BriefSummary = BriefSummary(title: "Title", oneLineSummary: "One line.", keyPoints: [SummaryPoint(title: "A point", detail: "Why it matters.")]),
        availability: ProviderAvailability = .available,
        errors: [AIError] = [],
        hangs: Bool = false,
        questions: [WrittenQuestion] = [],
        disputedAnswers: Set<String> = []
    ) {
        self.availability = availability
        self.errors = Mutex(errors)
        self.hangs = hangs
        self.questions = Mutex(questions)
        self.correctAnswers = Set(questions.map(\.correctAnswer))
        self.disputedAnswers = disputedAnswers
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
        if let output = solution(to: request) as? Output { return output }
        recorded.withLock { $0.append(request) }
        if hangs { try await Task.sleep(for: .seconds(60)) }
        if let error = errors.withLock({ $0.isEmpty ? nil : $0.removeFirst() }) { throw error }
        if let output = chunkSummary as? Output { return output }
        if let output = briefSummary as? Output { return output }
        if let output = nextQuestion(for: request) as? Output { return output }
        throw AIError.unsupportedOutputType
    }

    private func nextQuestion(for request: GenerationRequest) -> WrittenQuestion? {
        questions.withLock { left in
            guard let index = left.firstIndex(where: { request.prompt.contains($0.quote) }) else { return left.first }
            return left.count > 1 ? left.remove(at: index) : left[index]
        }
    }

    /// Finds the correct answer among the options in the prompt, or claims every option fits when it is disputed.
    /// Not recorded, so tests count only the questions asked for.
    private func solution(to request: GenerationRequest) -> SolvedQuestion {
        let options = request.prompt.split(separator: "\n").suffix(4).map { String($0.dropFirst(3)) }
        if !disputedAnswers.isDisjoint(with: options) { return SolvedQuestion(rightOptions: [1, 2, 3, 4]) }
        return SolvedQuestion(rightOptions: options.indices.filter { correctAnswers.contains(options[$0]) }.map { $0 + 1 })
    }
}
