//
//  RecordingState.swift
//  SmartBrief
//

import Foundation

enum RecordingState: Equatable {
    case idle
    case starting
    case recording
    /// The microphone was taken away. Everything so far is saved, and recording can go on.
    case interrupted
    case saving
    case failed(RecordingFailure)
}
