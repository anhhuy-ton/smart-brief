//
//  RecordingActivityAttributes.swift
//  SmartBrief
//
//  What the app tells the Lock Screen and Dynamic Island about a recording.
//  Built into both the app and the widget extension.
//

import ActivityKit
import Foundation

nonisolated struct RecordingActivityAttributes: ActivityAttributes {
    nonisolated enum Phase: String, Codable, Hashable {
        case recording
        /// The microphone is taken by a call or another app.
        case paused
        case saving
        case saved
        /// Recording ended because of a problem. The audio up to then is saved.
        case stopped
    }

    nonisolated struct ContentState: Codable, Hashable {
        var phase: Phase
        /// Seconds recorded when this state was made.
        var elapsed: TimeInterval
        var updatedAt: Date

        /// The start of a clock that shows the right time without further updates.
        var clockStart: Date { updatedAt.addingTimeInterval(-elapsed) }

        /// Without news from the app by then, it has probably closed. The clock stops here by itself,
        /// because iOS can take another minute to mark the activity stale.
        var clockEnd: Date { updatedAt.addingTimeInterval(60) }
    }
}
