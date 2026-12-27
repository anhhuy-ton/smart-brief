//
//  SpeechModel.swift
//  SmartBrief
//

import Foundation

/// A speech model on this device, or the one that will be downloaded.
nonisolated struct SpeechModel: Identifiable, Equatable, Sendable {
    enum State: Sendable {
        /// Makes the transcripts.
        case active
        /// Will make the transcripts once it is downloaded.
        case notDownloaded
        /// Its download stopped halfway. It goes on with the next transcript.
        case incomplete
        /// Left from an earlier version or device setting.
        case unused
    }

    /// The name its maker gave it, such as "openai_whisper-tiny".
    let id: String
    let name: String
    let state: State
    let isEnglishOnly: Bool
    /// Nil when nothing is on disk.
    let folder: URL?
    let downloadedAt: Date?
}
