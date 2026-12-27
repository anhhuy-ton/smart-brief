//
//  QuizFailure.swift
//  SmartBrief
//

import Foundation

enum QuizFailure: Equatable {
    /// The model answered, but too few of its questions passed the checks.
    case tooFewQuestions
    /// The model could not be used, for the same reasons as a summary.
    case model(SummaryFailure)

    init(_ error: any Error) {
        self = error as? AIError == .invalidOutput ? .tooFewQuestions : .model(SummaryFailure(error))
    }

    var canRetry: Bool {
        switch self {
        case .tooFewQuestions: true
        case .model(let failure): failure.canRetry
        }
    }

    var message: String {
        switch self {
        case .tooFewQuestions: String(localized: "SmartBrief could not write enough good questions from this lecture. Another try may work.")
        case .model(.cancelled): String(localized: "It stopped before the questions were ready.")
        case .model(.unsupportedDevice): String(localized: "Quizzes need a device with Apple Intelligence.")
        case .model(.unsupportedLanguage): String(localized: "Apple Intelligence does not support this language yet.")
        case .model(.blocked): String(localized: "Apple Intelligence declined to write questions about this content.")
        case .model(.failed): String(localized: "Apple Intelligence stopped with an error while writing the questions.")
        case .model(let failure): failure.message
        }
    }
}
