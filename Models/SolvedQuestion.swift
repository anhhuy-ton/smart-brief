//
//  SolvedQuestion.swift
//  SmartBrief
//

import Foundation

/// The model's own answer to a question it wrote, given without seeing which option it marked as correct.
nonisolated struct SolvedQuestion: StructuredOutput, Hashable {
    /// Every option that fits, counted from 1.
    let rightOptions: [Int]
}
