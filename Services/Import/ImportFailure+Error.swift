//
//  ImportFailure+Error.swift
//  SmartBrief
//
//  Turns an error from any import step into the code stored on the Brief.
//

import Foundation

nonisolated extension ImportFailure {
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
