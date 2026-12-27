//
//  QuizQuestion.swift
//  SmartBrief
//

import Foundation

nonisolated struct QuizQuestion: Codable, Sendable, Hashable {
    let prompt: String
    let options: [String]
    let correctOptionIndex: Int
    let explanation: String
    /// Where the lecture gives the answer, in seconds.
    let start: TimeInterval
}
