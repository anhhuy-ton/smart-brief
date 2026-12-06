//
//  AudioExtractionError.swift
//  SmartBrief
//

import Foundation

nonisolated enum AudioExtractionError: Error, Equatable {
    case unsupportedFormat(String)
    case noAudioTrack
    case exportFailed(String)
}
