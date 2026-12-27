//
//  QuizService.swift
//  SmartBrief
//
//  Makes the quiz of a Brief and saves it, with every finished try.
//

import Foundation
import SwiftData

@MainActor
final class QuizService {
    private let provider: any LanguageModelProviding
    private let generator: QuizGenerator
    private let context: ModelContext

    init(provider: any LanguageModelProviding, context: ModelContext) {
        self.provider = provider
        self.context = context
        generator = QuizGenerator(provider: provider, estimator: CharacterTokenEstimator())
    }

    /// Replaces the questions of an earlier quiz, but only once the new ones are ready.
    func makeQuiz(for brief: Brief, onProgress: @escaping @MainActor @Sendable (Double) -> Void = { _ in }) async throws {
        try await provider.requireAvailable(for: brief.locale)
        let segments = brief.orderedSegments.map { TranscriptSegment(text: $0.text, start: $0.start, end: $0.end) }
        let questions = try await generator.questions(
            from: segments,
            near: brief.summary?.points.compactMap(\.start) ?? [],
            avoiding: brief.quiz?.questions ?? [],
            locale: brief.locale
        ) { await onProgress($0) }
        try Task.checkCancellation()
        brief.quiz = Quiz(questions: questions, attempts: brief.quiz?.attempts ?? [])
        try context.save()
    }

    func save(_ attempt: QuizAttempt, for brief: Brief) {
        brief.quiz?.attempts.append(attempt)
        try? context.save()
    }
}
