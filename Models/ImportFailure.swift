//
//  ImportFailure.swift
//  SmartBrief
//
//  Why an import stopped. Stored on the Brief as a code, not as text,
//  so the message follows the app's language when it is shown.
//

import Foundation

nonisolated enum ImportFailure: String, Codable, Sendable, CaseIterable {
    case cancelled
    case unsupportedFormat
    case noAudioTrack
    case unreadableAudio
    case audioMissing
    case modelNotReady
    case unsupportedLanguage
    case unsupportedDevice
    case noSpeech
    case transcriptionFailed

    init(_ error: any Error) {
        if error is CancellationError {
            self = .cancelled
            return
        }
        if let extractionError = error as? AudioExtractionError {
            switch extractionError {
            case .unsupportedFormat: self = .unsupportedFormat
            case .noAudioTrack: self = .noAudioTrack
            case .exportFailed: self = .unreadableAudio
            }
            return
        }
        if case ImportServiceError.audioMissing? = error as? ImportServiceError {
            self = .audioMissing
            return
        }
        switch error as? AIError {
        case .unavailable(reason: .modelNotReady):
            self = .modelNotReady
        case .unsupportedLocale, .unavailable(reason: .unsupportedLocale):
            self = .unsupportedLanguage
        case .unavailable(reason: .unsupportedDevice):
            self = .unsupportedDevice
        case .emptyTranscript:
            self = .noSpeech
        default:
            self = .transcriptionFailed
        }
    }
}
