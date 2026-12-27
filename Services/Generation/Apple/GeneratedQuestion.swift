//
//  GeneratedQuestion.swift
//  SmartBrief
//

import FoundationModels

/// The model writes the fields in this order: it picks the fact first, so the question and answer follow from it.
@Generable
nonisolated struct GeneratedQuestion {
    @Guide(description: "One or two sentences copied word for word from the transcript that state an important fact")
    var quote: String

    @Guide(description: "A question that this fact answers, clear without seeing the transcript")
    var prompt: String

    @Guide(description: "The correct answer, a few words long")
    var correctAnswer: String

    @Guide(description: "Why this answer is right, in one or two sentences")
    var explanation: String

    @Guide(description: "Believable but clearly wrong answers, about as long as the correct one", .count(3))
    var wrongAnswers: [String]
}
