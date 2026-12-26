//
//  RecordingSpace.swift
//  SmartBrief
//

import Foundation

/// How much free storage a recording needs, and how much there is.
nonisolated struct RecordingSpace: Sendable {
    enum Level: Equatable, Sendable {
        case enough
        /// Less than two hours of recording left.
        case low
        /// Stop now, while there is still room to join and save the recording.
        case full
    }

    /// Nil when the system cannot tell.
    let freeBytes: @Sendable () -> Int64?

    /// Kept free for joining the parts and for the database.
    static let reserve: Int64 = 200_000_000
    static let twoHours = Int64(SegmentedAudioWriter.bytesPerSecond) * 2 * 3600

    var level: Level {
        guard let free = freeBytes() else { return .enough }
        if free < Self.reserve { return .full }
        return free < Self.reserve + Self.twoHours ? .low : .enough
    }

    static let device = RecordingSpace {
        let values = try? URL.applicationSupportDirectory.deletingLastPathComponent()
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage
    }
}
