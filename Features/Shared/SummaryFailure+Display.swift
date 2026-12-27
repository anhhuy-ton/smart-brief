//
//  SummaryFailure+Display.swift
//  SmartBrief
//

import Foundation

extension SummaryFailure {
    var message: String {
        switch self {
        case .cancelled: String(localized: "It stopped before it was done. Your transcript is safe.")
        case .turnedOff: String(localized: "Turn on Apple Intelligence in the Settings app, under Apple Intelligence & Siri, then try again.")
        case .modelNotReady: String(localized: "Apple Intelligence is still downloading. Try again in a while.")
        case .unsupportedDevice: String(localized: "Summaries need a device with Apple Intelligence. You can still read the transcript.")
        case .unsupportedLanguage: String(localized: "Apple Intelligence does not support this language yet. You can still read the transcript.")
        case .blocked: String(localized: "Apple Intelligence declined to summarize this content. You can still read the transcript.")
        case .failed: String(localized: "Something went wrong while summarizing. Your transcript is safe.")
        }
    }

    /// False when trying again on this device cannot help.
    var canRetry: Bool {
        switch self {
        case .unsupportedDevice, .unsupportedLanguage: false
        case .cancelled, .turnedOff, .modelNotReady, .blocked, .failed: true
        }
    }
}
