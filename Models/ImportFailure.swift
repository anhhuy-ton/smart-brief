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
}
