//
//  QuizModelsTests.swift
//  SmartBriefTests
//

import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

struct QuizModelsTests {
    @Test func generatedQuestionDecodesIntoAppModel() throws {
        let copy = GeneratedQuestion(
            quote: "Light drives photosynthesis.",
            prompt: "What drives photosynthesis?",
            correctAnswer: "Light",
            explanation: "Plants absorb light.",
            wrongAnswers: ["Salt", "Sand", "Oil"]
        )
        let decoded = try JSONDecoder().decode(WrittenQuestion.self, from: Data(copy.generatedContent.jsonString.utf8))
        #expect(decoded == WrittenQuestion(
            quote: "Light drives photosynthesis.",
            prompt: "What drives photosynthesis?",
            correctAnswer: "Light",
            explanation: "Plants absorb light.",
            wrongAnswers: ["Salt", "Sand", "Oil"]
        ))
    }

    @Test func schemaListsTheAppModelFields() throws {
        let schema = try String(decoding: JSONEncoder().encode(WrittenQuestion.foundationModelsSchema), as: UTF8.self)
        for field in ["quote", "prompt", "correctAnswer", "explanation", "wrongAnswers"] {
            #expect(schema.contains(field), "Schema is missing \(field)")
        }
    }
}
