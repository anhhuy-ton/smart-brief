//
//  RecordingFailure+Display.swift
//  SmartBrief
//

import Foundation

extension RecordingFailure {
    var title: String {
        switch self {
        case .microphoneDenied: String(localized: "SmartBrief cannot use the microphone")
        case .microphoneUnavailable: String(localized: "The microphone is not available")
        case .notEnoughSpace: String(localized: "Not enough storage to record")
        case .storageFull: String(localized: "Recording stopped: storage is full")
        case .writeFailed: String(localized: "Recording stopped")
        case .saveFailed: String(localized: "Could not save the recording")
        case .noAudio: String(localized: "Nothing was recorded")
        }
    }

    var message: String {
        switch self {
        case .microphoneDenied: String(localized: "Turn on Microphone for SmartBrief in Settings.")
        case .microphoneUnavailable: String(localized: "Close other apps that use the microphone, then try again.")
        case .notEnoughSpace: String(localized: "Free up some space on this iPhone, then try again.")
        case .storageFull, .writeFailed: String(localized: "Everything up to this point is saved.")
        case .saveFailed: String(localized: "The audio is still on this iPhone. You can try again, or find it later in the Library.")
        case .noAudio: String(localized: "Check the microphone, then try again.")
        }
    }

    /// True when there is audio on disk to make a Brief from.
    var hasAudio: Bool {
        switch self {
        case .storageFull, .writeFailed, .saveFailed: true
        case .microphoneDenied, .microphoneUnavailable, .notEnoughSpace, .noAudio: false
        }
    }
}
