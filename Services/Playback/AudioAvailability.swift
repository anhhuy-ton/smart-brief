//
//  AudioAvailability.swift
//  SmartBrief
//

enum AudioAvailability: Equatable {
    case ready
    /// The audio was deleted to free up space.
    case deleted
    /// The file is missing or cannot be read.
    case unreadable
}
