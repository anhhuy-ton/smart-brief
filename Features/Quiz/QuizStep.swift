//
//  QuizStep.swift
//  SmartBrief
//

import Foundation

enum QuizStep: Equatable {
    case writing(fraction: Double)
    case question(Int)
    case result(QuizAttempt)
    case failed(QuizFailure)
}
