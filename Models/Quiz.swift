//
//  Quiz.swift
//  SmartBrief
//
//  The questions of one lecture and every finished try, saved with its Brief.
//

import Foundation

nonisolated struct Quiz: Codable, Hashable, Sendable {
    var questions: [QuizQuestion]
    /// Oldest first. Kept when new questions replace the old ones.
    var attempts: [QuizAttempt] = []
}
