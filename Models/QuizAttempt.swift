//
//  QuizAttempt.swift
//  SmartBrief
//

import Foundation

nonisolated struct QuizAttempt: Codable, Hashable, Sendable {
    let finishedAt: Date
    let correct: Int
    let total: Int
}
