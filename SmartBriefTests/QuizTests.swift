//
//  QuizTests.swift
//  SmartBriefTests
//

import Foundation
import SwiftData
import Testing
@testable import SmartBrief

private let facts = [
    "Chlorophyll absorbs sunlight inside chloroplasts",
    "Stomata let carbon dioxide enter leaves",
    "Roots draw water from soil",
    "Glucose stores chemical energy",
    "Oxygen leaves plants as waste",
]

private let lecture = facts.enumerated().map {
    TranscriptSegment(text: $1, start: Double($0) * 100, end: Double($0) * 100 + 90)
}

private func written(_ fact: Int, prompt: String? = nil, wrong: [String] = ["Salt", "Sand", "Oil"]) -> WrittenQuestion {
    WrittenQuestion(quote: facts[fact], prompt: prompt ?? "Why \(facts[fact])?", correctAnswer: "Answer \(fact)", explanation: "Because.", wrongAnswers: wrong)
}

struct QuizGeneratorTests {
    private let english = Locale(identifier: "en")

    private func questions(_ model: RecordingLanguageModelProvider, near keyTimes: [TimeInterval] = [], avoiding old: [QuizQuestion] = []) async throws -> [QuizQuestion] {
        try await QuizGenerator(provider: model, estimator: CharacterTokenEstimator()).questions(from: lecture, near: keyTimes, avoiding: old, locale: english)
    }

    @Test func questionsKeepTheirAnswerAndGetATimeInLectureOrder() async throws {
        let found = try await questions(RecordingLanguageModelProvider(questions: [written(3), written(0), written(2)]))
        #expect(found.map(\.start) == [0, 200, 300])
        #expect(found.map { $0.options[$0.correctOptionIndex] } == ["Answer 0", "Answer 2", "Answer 3"])
        #expect(found.allSatisfy { Set($0.options).count == 4 })
    }

    @Test func badQuestionsAreReplaced() async throws {
        let sameAnswers = written(1, wrong: ["Salt", "salt.", "Oil"])
        let notInLecture = WrittenQuestion(quote: "Whales sing songs", prompt: "Who sings?", correctAnswer: "Whales", explanation: "", wrongAnswers: ["Salt", "Sand", "Oil"])
        let found = try await questions(RecordingLanguageModelProvider(questions: [notInLecture, sameAnswers, written(0), written(1), written(2)]))
        #expect(found.map(\.start) == [0, 100, 200])
        #expect(found.allSatisfy { Set($0.options.map { $0.lowercased() }).count == 4 })
    }

    @Test func questionsTheModelCannotSolveItselfAreDropped() async throws {
        let model = RecordingLanguageModelProvider(questions: [written(0), written(1), written(2), written(3)], disputedAnswers: ["Answer 1"])
        #expect(try await questions(model).map(\.start) == [0, 200, 300])
    }

    @Test(arguments: ["Which cells?", "What does the transcript say?"])
    func leakedAnswersAndMentionsOfTheTextAreDropped(prompt: String) async throws {
        let bad = WrittenQuestion(quote: facts[4], prompt: prompt, correctAnswer: "Cells", explanation: "", wrongAnswers: ["Salt", "Sand", "Oil"])
        let model = RecordingLanguageModelProvider(questions: [bad, written(0), written(1), written(2)])
        #expect(try await questions(model).map(\.start) == [0, 100, 200])
    }

    @Test func asksNearTheKeyPoints() async throws {
        let long = (0..<60).map { TranscriptSegment(text: "word\($0) " + String(repeating: "filler ", count: 200), start: Double($0) * 100, end: Double($0) * 100 + 90) }
        let model = RecordingLanguageModelProvider(errors: Array(repeating: .contentBlocked, count: 30))
        _ = try? await QuizGenerator(provider: model, estimator: CharacterTokenEstimator())
            .questions(from: long, near: [3000, 4000, 5000], locale: english)
        #expect(!model.requests.isEmpty)
        #expect(!model.requests.contains { $0.prompt.contains("word0 ") })
        #expect(model.requests.contains { $0.prompt.contains("word30 ") })
    }

    @Test func aRefusedQuestionIsAskedAgain() async throws {
        let model = RecordingLanguageModelProvider(errors: [.contentBlocked], questions: [written(0), written(1), written(2)])
        #expect(try await questions(model).count == 3)
    }

    @Test func oldQuestionsDoNotComeBack() async throws {
        let old = try await questions(RecordingLanguageModelProvider(questions: [written(0), written(1), written(2)]))
        let model = RecordingLanguageModelProvider(questions: [written(0), written(1), written(3), written(4), written(1, prompt: "How does gas get in?")])
        let new = try await questions(model, avoiding: old)
        #expect(Set(new.map(\.prompt)).isDisjoint(with: old.map(\.prompt)))
        // Listing old questions makes the model copy them.
        #expect(model.requests.allSatisfy { !$0.prompt.contains(old[0].prompt) })
    }

    @Test func givesUpWhenThereAreTooFewGoodQuestions() async {
        await #expect(throws: AIError.invalidOutput) { try await questions(RecordingLanguageModelProvider(questions: [written(0)])) }
        let refusing = RecordingLanguageModelProvider(errors: Array(repeating: .contentBlocked, count: 30))
        await #expect(throws: AIError.contentBlocked) { try await questions(refusing) }
    }

    @Test func aLongLectureGetsFiveQuestionsFromAllOfIt() async throws {
        let long = (0..<400).map {
            TranscriptSegment(text: "word\($0) " + String(repeating: "filler ", count: 30), start: Double($0) * 10, end: Double($0) * 10 + 9)
        }
        let asked = RecordingLanguageModelProvider(errors: Array(repeating: .contentBlocked, count: 30))
        _ = try? await QuizGenerator(provider: asked, estimator: CharacterTokenEstimator()).questions(from: long, locale: english)
        #expect(Set(asked.requests.prefix(5).map(\.prompt)).count == 5)
        #expect(asked.requests.first?.prompt.contains("word0 ") == true)
        #expect(asked.requests[4].prompt.contains("word3"))
    }
}

@MainActor
struct QuizViewModelTests {
    private let environment: ImportTestEnvironment
    private let brief: Brief

    init() throws {
        environment = try ImportTestEnvironment()
        brief = Brief(title: "Plants", source: .file, locale: Locale(identifier: "en"))
        environment.context.insert(brief)
        lecture.forEach(brief.append)
    }

    private func model(_ provider: RecordingLanguageModelProvider) -> QuizViewModel {
        QuizViewModel(brief: brief, service: environment.dependencies(languageModel: provider).quizzes)
    }

    private func firstQuiz() -> RecordingLanguageModelProvider {
        RecordingLanguageModelProvider(questions: [written(0), written(1), written(2)])
    }

    private func answerAll(_ quiz: QuizViewModel, wrong: Int = 0) {
        for index in quiz.questions.indices {
            let correct = quiz.questions[index].correctOptionIndex
            quiz.pick(index < wrong ? (correct + 1) % 4 : correct)
            quiz.next()
        }
    }

    @Test func finishedQuizIsScoredAndSaved() async throws {
        let quiz = model(firstQuiz())
        await quiz.writeQuestions()?.value
        #expect(quiz.step == .question(0))

        answerAll(quiz, wrong: 1)

        let attempt = try #require(brief.quiz?.attempts.first)
        #expect(attempt.correct == 2)
        #expect(attempt.total == 3)
        #expect(quiz.step == .result(attempt))
    }

    @Test func onlyTheFirstPickCounts() async {
        let quiz = model(firstQuiz())
        await quiz.writeQuestions()?.value
        let correct = quiz.questions[0].correctOptionIndex
        quiz.next()
        #expect(quiz.step == .question(0))
        quiz.pick((correct + 1) % 4)
        quiz.pick(correct)
        #expect(quiz.correctCount == 0)
        #expect(quiz.pickedOption == (correct + 1) % 4)
    }

    @Test func savedQuestionsOpenWithoutTheModel() async {
        await model(firstQuiz()).writeQuestions()?.value
        let provider = RecordingLanguageModelProvider()
        let quiz = model(provider)
        quiz.start()
        #expect(quiz.step == .question(0))
        #expect(provider.requests.isEmpty)
    }

    @Test func newQuestionsKeepTheScores() async {
        let first = model(firstQuiz())
        await first.writeQuestions()?.value
        answerAll(first)

        let prompts = ["Where is light caught?", "How does gas get in?", "Who brings moisture?", "Which sugar matters?", "What escapes?"]
        let quiz = model(RecordingLanguageModelProvider(questions: prompts.enumerated().map { written($0, prompt: $1) }))
        await quiz.writeQuestions()?.value
        #expect(quiz.step == .question(0))
        #expect(quiz.questions.allSatisfy { prompts.contains($0.prompt) })
        #expect(brief.quiz?.attempts.count == 1)
    }

    @Test func failedNewQuestionsKeepTheOldOnes() async {
        await model(firstQuiz()).writeQuestions()?.value
        let old = brief.quiz
        let quiz = model(RecordingLanguageModelProvider(availability: .unavailable(reason: .disabledByUser)))
        await quiz.writeQuestions()?.value
        #expect(quiz.step == .failed(.model(.turnedOff)))
        #expect(brief.quiz == old)
        quiz.restart()
        #expect(quiz.step == .question(0))
    }

    @Test func tooFewQuestionsIsToldApartFromAModelError() async {
        let copying = model(RecordingLanguageModelProvider(questions: [written(0)]))
        await copying.writeQuestions()?.value
        #expect(copying.step == .failed(.tooFewQuestions))
        let broken = model(RecordingLanguageModelProvider(errors: [.engineFailure(message: "boom")]))
        await broken.writeQuestions()?.value
        #expect(broken.step == .failed(.model(.failed)))
    }

    @Test func leavingStopsTheWork() async {
        let quiz = model(RecordingLanguageModelProvider(hangs: true))
        let task = quiz.writeQuestions()
        quiz.cancel()
        await task?.value
        #expect(quiz.step == .failed(.model(.cancelled)))
        #expect(brief.quiz == nil)
    }

    @Test func transcribingAgainClearsTheQuiz() async {
        await model(firstQuiz()).writeQuestions()?.value
        brief.resetForRetry()
        #expect(brief.quiz == nil)
    }
}
