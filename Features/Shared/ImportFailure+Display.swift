//
//  ImportFailure+Display.swift
//  SmartBrief
//

import Foundation

extension ImportFailure {
    var message: String {
        switch self {
        case .cancelled: String(localized: "Cancelled")
        case .unsupportedFormat: String(localized: "This file type is not supported")
        case .noAudioTrack: String(localized: "This file has no audio")
        case .unreadableAudio: String(localized: "Could not read the audio")
        case .audioMissing: String(localized: "The audio file is missing")
        case .modelNotReady: String(localized: "Speech model not downloaded")
        case .unsupportedLanguage: String(localized: "Language not supported")
        case .unsupportedDevice: String(localized: "This device is not supported")
        case .noSpeech: String(localized: "No speech found")
        case .transcriptionFailed: String(localized: "Transcription failed")
        }
    }
}
