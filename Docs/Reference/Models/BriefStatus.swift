//
//  BriefStatus.swift
//  SmartBrief
//

import Foundation

nonisolated enum BriefStatus: String, Codable, Sendable, CaseIterable {
    case importing
    case transcribing
    case ready
    case failed
}
