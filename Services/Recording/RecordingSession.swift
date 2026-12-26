//
//  RecordingSession.swift
//  SmartBrief
//

import Foundation

/// A recording that is not a Brief yet. Saved next to its audio, so it can be recovered if the app closes.
nonisolated struct RecordingSession: Codable, Identifiable, Hashable, Sendable {
    /// Becomes the Brief's id, so saving the same recording twice cannot create two Briefs.
    let id: UUID
    let startedAt: Date
    var localeIdentifier: String

    init(id: UUID = UUID(), startedAt: Date = .now, locale: Locale) {
        self.id = id
        self.startedAt = startedAt
        localeIdentifier = locale.identifier
    }

    var locale: Locale { Locale(identifier: localeIdentifier) }
}

nonisolated struct UnfinishedRecording: Identifiable, Hashable, Sendable {
    let session: RecordingSession
    let duration: TimeInterval

    var id: UUID { session.id }
}
