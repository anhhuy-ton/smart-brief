//
//  StopRecordingIntent.swift
//  SmartBrief
//

import ActivityKit
import AppIntents

/// The stop button on the Lock Screen and in the Dynamic Island.
/// iOS runs it inside the app, not in the widget, because it is a `LiveActivityIntent`.
struct StopRecordingIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop recording"
    static let isDiscoverable = false

    /// Set by the app. Saves the recording before it returns, so iOS keeps the app awake until then.
    @MainActor static var stop: (() async -> Void)?

    @MainActor
    func perform() async throws -> some IntentResult {
        if let stop = Self.stop {
            await stop()
        } else {
            // The app had closed, so nothing is recording. The Library offers what was saved.
            for activity in Activity<RecordingActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
        return .result()
    }
}
