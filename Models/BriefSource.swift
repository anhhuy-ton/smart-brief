//
//  BriefSource.swift
//  SmartBrief
//

import Foundation

nonisolated enum BriefSource: String, Codable, Sendable, CaseIterable {
    case file
    case photos
    case recording
}
