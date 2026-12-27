//
//  QuizViewModel.swift
//  SmartBrief
//
//  One visit to the quiz: writes the questions if there are none, then asks them.
//

import Combine
import Foundation

@MainActor
final class QuizViewModel: ObservableObject {
    @Published private(set) var step: QuizStep = .writing(fraction: 0)
    @Published private(set) var questions: [QuizQuestion] = []
    /// The option picked for the question on screen. Nil until the student answers.
    @Published private(set) var pickedOption: Int?
    @Published private(set) var correctCount = 0

    let brief: Brief
    private let service: QuizService
    private var task: Task<Void, Never>?

    init(brief: Brief, service: QuizService) {
        self.brief = brief
        self.service = service
    }

    var question: QuizQuestion? {
        guard case .question(let index) = step, questions.indices.contains(index) else { return nil }
        return questions[index]
    }

    var isLastQuestion: Bool {
        step == .question(questions.count - 1)
    }

    /// Opens the saved questions, or writes the first ones.
    func start() {
        guard task == nil, questions.isEmpty else { return }
        if brief.quiz == nil {
            writeQuestions()
        } else {
            restart()
        }
    }

    /// Asks the saved questions from the beginning.
    func restart() {
        guard let quiz = brief.quiz, !quiz.questions.isEmpty else { return }
        questions = quiz.questions
        correctCount = 0
        pickedOption = nil
        step = .question(0)
    }

    @discardableResult
    func writeQuestions() -> Task<Void, Never>? {
        guard task == nil else { return nil }
        step = .writing(fraction: 0)
        let task = Task {
            do {
                try await service.makeQuiz(for: brief) { [weak self] in self?.step = .writing(fraction: $0) }
                restart()
            } catch {
                // Engines report a stop in their own ways.
                step = .failed(Task.isCancelled ? .model(.cancelled) : QuizFailure(error))
            }
            self.task = nil
        }
        self.task = task
        return task
    }

    func cancel() {
        task?.cancel()
    }

    func pick(_ option: Int) {
        guard let question, pickedOption == nil else { return }
        pickedOption = option
        if option == question.correctOptionIndex { correctCount += 1 }
    }

    func next() {
        guard case .question(let index) = step, pickedOption != nil else { return }
        if isLastQuestion {
            let attempt = QuizAttempt(finishedAt: .now, correct: correctCount, total: questions.count)
            service.save(attempt, for: brief)
            step = .result(attempt)
        } else {
            pickedOption = nil
            step = .question(index + 1)
        }
    }
}
