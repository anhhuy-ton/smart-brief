//
//  WrittenQuestion.swift
//  SmartBrief
//

import Foundation

/// One question as the model writes it. The app checks it, mixes the answers and finds its time.
nonisolated struct WrittenQuestion: StructuredOutput, Hashable {
    /// The words of the lecture that hold the answer.
    let quote: String
    let prompt: String
    let correctAnswer: String
    let explanation: String
    let wrongAnswers: [String]
}
