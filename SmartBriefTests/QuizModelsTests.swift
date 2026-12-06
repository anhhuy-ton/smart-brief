//
//  QuizModelsTests.swift
//  SmartBriefTests
//

import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

private let modelIsAvailable = SystemLanguageModel.default.isAvailable

struct QuizDecodingTests {
    @Test func quizCopyDecodesIntoAppModel() throws {
        let question = GeneratedQuizQuestion(
            prompt: "What do plants need for photosynthesis?",
            options: ["Light", "Salt", "Sand", "Oil"],
            correctOptionIndex: 0,
            explanation: "Light drives photosynthesis."
        )
        let copy = GeneratedQuiz(questions: [question])
        let decoded = try JSONDecoder().decode(Quiz.self, from: Data(copy.generatedContent.jsonString.utf8))
        #expect(decoded == Quiz(questions: [
            QuizQuestion(
                prompt: "What do plants need for photosynthesis?",
                options: ["Light", "Salt", "Sand", "Oil"],
                correctOptionIndex: 0,
                explanation: "Light drives photosynthesis."
            ),
        ]))
    }

    @Test func schemaListsTheAppModelFields() throws {
        let schema = try String(decoding: JSONEncoder().encode(Quiz.foundationModelsSchema), as: UTF8.self)
        for field in ["questions", "prompt", "options", "correctOptionIndex", "explanation"] {
            #expect(schema.contains(field), "Schema is missing \(field)")
        }
    }
}

struct QuizGenerationTests {
    @Test(.enabled(if: modelIsAvailable, "Needs Apple Intelligence on this device or Mac"))
    func generatesFiveValidQuestions() async throws {
        let request = GenerationRequest(
            instructions: "You write multiple-choice questions that test understanding of the text.",
            prompt: """
            Photosynthesis turns light, water and carbon dioxide into glucose and oxygen. \
            It happens inside chloroplasts, where chlorophyll absorbs sunlight. \
            Plants take in carbon dioxide through stomata and water through their roots.
            """,
            temperature: 0
        )
        let quiz = try await FoundationModelsProvider().generate(request, as: Quiz.self)
        #expect(quiz.questions.count == 5)
        for question in quiz.questions {
            print("[fm] \(question.prompt) -> \(question.options[safe: question.correctOptionIndex] ?? "?")")
            #expect(question.options.count == 4)
            #expect(question.options.indices.contains(question.correctOptionIndex))
            #expect(!question.explanation.isEmpty)
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
