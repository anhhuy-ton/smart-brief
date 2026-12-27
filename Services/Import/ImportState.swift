//
//  ImportState.swift
//  SmartBrief
//

import Foundation

enum ImportState: Equatable {
    case idle
    case downloadingModel(Double)
    case extracting
    case transcribing(fraction: Double, duration: TimeInterval)
    case summarizing(fraction: Double)
    case finished(briefID: UUID)
    /// `step` is where the import stopped, so the Processing screen marks the right row.
    case failed(ImportFailure, step: ImportStep, briefID: UUID?)
}

enum ImportStep: Equatable {
    case downloadModel
    case extractAudio
    case transcribe
}
