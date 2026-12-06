//
//  QuizQuestion.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct QuizQuestion: Codable, Sendable, Hashable {
    let prompt: String
    let options: [String]
    let correctOptionIndex: Int
    let explanation: String
}
