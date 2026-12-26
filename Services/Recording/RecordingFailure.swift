//
//  RecordingFailure.swift
//  SmartBrief
//

import Foundation

nonisolated enum RecordingFailure: Error, Equatable, Sendable {
    case microphoneDenied
    case microphoneUnavailable
    /// Not enough free space to start.
    case notEnoughSpace
    /// Ran out of space while recording. What was recorded so far is safe.
    case storageFull
    case writeFailed
    case saveFailed
    case noAudio
}
