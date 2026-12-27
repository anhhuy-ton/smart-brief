//
//  StorageUsage.swift
//  SmartBrief
//

import Foundation

/// Bytes on disk, by what they are for.
nonisolated struct StorageUsage: Equatable, Sendable {
    var audio: Int64 = 0
    /// Audio of recordings that are not saved as Briefs yet.
    var unfinishedRecordings: Int64 = 0
    var models: Int64 = 0
    var temporary: Int64 = 0
    /// Size of each speech model, by its id.
    var modelSizes: [String: Int64] = [:]
    /// Size of each file in the audio folder, by file name.
    var audioFiles: [String: Int64] = [:]

    var total: Int64 { audio + unfinishedRecordings + models + temporary }
}
