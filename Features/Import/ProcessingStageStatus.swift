//
//  ProcessingStageStatus.swift
//  SmartBrief
//

/// One step on the Processing screen.
enum ProcessingStageStatus: Equatable {
    case waiting
    case running
    case done
    case failed
}
