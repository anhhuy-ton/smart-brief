//
//  QuizGenerator.swift
//  SmartBrief
//
//  Divides the lecture into as many stretches as there are questions, and asks one
//  question about a short passage from each. A question that fails a check is dropped,
//  and the next try uses another passage of the same stretch.
//

import Foundation

nonisolated struct QuizGenerator: Sendable {
    static let fewestQuestions = 3
    static let mostQuestions = 5
    /// About two minutes of speech. Short passages are quicker, and a refused one costs little.
    private static let passageTokens = 600
    private static let smallestPassage = 150
    private static let triesPerQuestion = 5
    /// How long a lecturer may stay on a key point.
    private static let timePerKeyPoint: TimeInterval = 120
    /// The student has not read the text the model saw.
    private static let mentionsOfText = ["transcript", "passage", "đoạn văn", "văn bản"]
    /// Share of words two questions may have in common before they count as the same.
    private static let sameQuestion = 0.6

    let provider: any LanguageModelProviding
    let estimator: any TokenEstimating

    /// `keyTimes` are the times of the summary's key points: asking near them skips roll call and homework.
    /// `avoiding` holds earlier questions that must not come back. `onProgress` goes from 0 to 1.
    @concurrent
    func questions(
        from segments: [TranscriptSegment],
        near keyTimes: [TimeInterval] = [],
        avoiding old: [QuizQuestion] = [],
        locale: Locale,
        onProgress: @Sendable (Double) async -> Void = { _ in }
    ) async throws -> [QuizQuestion] {
        guard !segments.isEmpty else { throw AIError.emptyTranscript }
        // The system reports no room at all while the model is still loading after a restart.
        guard provider.capabilities.contextWindowTokens > 0 else { throw AIError.unavailable(reason: .modelNotReady) }

        // Even a short lecture is divided, so that each question has its own passage.
        let tokens = segments.reduce(0) { $0 + estimator.estimatedTokens(in: $1.text) }
        var budget = min(Self.passageTokens, tokens / Self.fewestQuestions + 1, ChunkBudget.tokens(for: provider.capabilities))
        while true {
            do {
                return try await questions(from: segments, near: keyTimes, avoiding: old, locale: locale, budget: budget, onProgress: onProgress)
            } catch AIError.contextWindowExceeded where budget / 2 >= Self.smallestPassage {
                // The token count is an estimate, so a passage can turn out too long.
                budget /= 2
            }
        }
    }

    private func questions(
        from segments: [TranscriptSegment],
        near keyTimes: [TimeInterval],
        avoiding old: [QuizQuestion],
        locale: Locale,
        budget: Int,
        onProgress: @Sendable (Double) async -> Void
    ) async throws -> [QuizQuestion] {
        let all = TranscriptChunker(tokenBudget: budget, estimator: estimator).chunks(from: segments)
        let important = all.filter { passage in
            keyTimes.contains { $0 < passage.end && $0 + Self.timePerKeyPoint > passage.start }
        }
        let passages = important.count >= Self.fewestQuestions ? important : all
        let wanted = min(max(passages.count, Self.fewestQuestions), Self.mostQuestions)
        let stretches = (0..<wanted).map { Self.stretch($0, of: wanted, in: passages, avoiding: old) }
        var found: [Int: QuizQuestion] = [:]
        var lastError = AIError.invalidOutput

        for attempt in 0..<(wanted * Self.triesPerQuestion) where found[attempt % wanted] == nil {
            try Task.checkCancellation()
            let stretch = stretches[attempt % wanted]
            let round = attempt / wanted
            let passage = stretch[round % stretch.count]
            let asked = old + found.values
            let spoken = segments.filter { $0.start >= passage.start && $0.start < passage.end }
            // The model picks the same fact again as long as it can see it.
            let unasked = spoken.filter { segment in !asked.contains { $0.start == segment.start } }
            let text = unasked.isEmpty ? passage.text : unasked.map(\.text).joined(separator: " ")
            let request = Prompts.question(
                about: text,
                temperature: round == 0 ? 0.3 : 0.7,
                locale: locale
            )
            do {
                let written = try await provider.generate(request, as: WrittenQuestion.self)
                if let question = Self.checked(written, in: spoken),
                   !asked.contains(where: { Self.isSame($0, question) }),
                   try await isSolvable(question, using: text) {
                    found[attempt % wanted] = question
                    await onProgress(Double(found.count) / Double(wanted))
                }
            } catch let error as AIError where error == .contentBlocked || error == .invalidOutput {
                lastError = error
            }
        }
        guard found.count >= Self.fewestQuestions else { throw lastError }
        return found.values.sorted { $0.start < $1.start }
    }

    /// The model answers its own question without the key. Another answer means the key is wrong or two options fit.
    private func isSolvable(_ question: QuizQuestion, using text: String) async throws -> Bool {
        let solved = try await provider.generate(Prompts.solution(to: question, using: text), as: SolvedQuestion.self)
        return Set(solved.rightOptions) == [question.correctOptionIndex + 1]
    }

    /// The passages to try for one stretch: its own, those without an earlier question first, then the rest of the lecture.
    private static func stretch(_ index: Int, of count: Int, in passages: [TranscriptChunk], avoiding old: [QuizQuestion]) -> [TranscriptChunk] {
        let range = (index * passages.count / count)..<((index + 1) * passages.count / count)
        let isUsed = { (passage: TranscriptChunk) in old.contains { $0.start >= passage.start && $0.start < passage.end } }
        let own = passages[range]
        let others = passages[..<range.lowerBound] + passages[range.upperBound...]
        return own.filter { !isUsed($0) } + own.filter(isUsed) + others.shuffled()
    }

    /// Nil when the answers are not four different ones, or when the lecture never says what the question is about.
    private static func checked(_ written: WrittenQuestion, in spoken: [TranscriptSegment]) -> QuizQuestion? {
        let options = ([written.correctAnswer] + written.wrongAnswers).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let prompt = written.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard options.count == 4, !prompt.isEmpty, !options.contains(""),
              !mentionsOfText.contains(where: prompt.lowercased().contains),
              Set(options.map(normalized)).count == 4 else { return nil }

        // "Cells" next to "plant cells" leaves two right answers, and a question that names its answer is no question.
        let words = options.map(KeyPointLocator.words)
        guard !words[0].isSubset(of: KeyPointLocator.words(in: prompt)),
              words.dropFirst().allSatisfy({ !$0.isSubset(of: words[0]) && !words[0].isSubset(of: $0) })
        else { return nil }

        let locator = KeyPointLocator(segments: spoken)
        guard let start = locator.start(of: written.quote) else { return nil }

        // The model tends to favor one position, so the app decides where the correct answer goes.
        let shuffled = options.shuffled()
        guard let correct = shuffled.firstIndex(of: options[0]) else { return nil }
        return QuizQuestion(prompt: prompt, options: shuffled, correctOptionIndex: correct, explanation: written.explanation, start: start)
    }

    private static func isSame(_ first: QuizQuestion, _ second: QuizQuestion) -> Bool {
        let words = (KeyPointLocator.words(in: first.prompt), KeyPointLocator.words(in: second.prompt))
        let shared = Double(words.0.intersection(words.1).count)
        return shared / Double(max(words.0.union(words.1).count, 1)) >= sameQuestion
    }

    private static func normalized(_ answer: String) -> String {
        answer.lowercased().trimmingCharacters(in: .punctuationCharacters)
    }
}
