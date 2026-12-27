//
//  SummaryFailure+Error.swift
//  SmartBrief
//

import Foundation

nonisolated extension SummaryFailure {
    init(_ error: any Error) {
        if error is CancellationError {
            self = .cancelled
            return
        }
        switch error as? AIError {
        case .unavailable(reason: .disabledByUser): self = .turnedOff
        case .unavailable(reason: .modelNotReady): self = .modelNotReady
        case .unavailable(reason: .unsupportedDevice): self = .unsupportedDevice
        case .unsupportedLocale, .unavailable(reason: .unsupportedLocale): self = .unsupportedLanguage
        case .contentBlocked: self = .blocked
        default: self = .failed
        }
    }
}
