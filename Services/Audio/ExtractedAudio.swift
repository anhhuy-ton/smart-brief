//
//  ExtractedAudio.swift
//  SmartBrief
//

import Foundation

/// An audio file the app owns, inside its audio folder.
nonisolated struct ExtractedAudio: Sendable, Equatable {
    /// Store this on `Brief.audioFileName`; never store the full path.
    let fileName: String
    let duration: TimeInterval
}
