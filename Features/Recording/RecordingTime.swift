//
//  RecordingTime.swift
//  SmartBrief
//

import Foundation

enum RecordingTime {
    /// "12:48", or "1:02:05" from one hour.
    static func text(_ seconds: TimeInterval) -> String {
        let duration = Duration.seconds(seconds.rounded(.down))
        return seconds < 3600
            ? duration.formatted(.time(pattern: .minuteSecond(padMinuteToLength: 2)))
            : duration.formatted(.time(pattern: .hourMinuteSecond))
    }
}
