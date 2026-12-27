//
//  SummaryPoint.swift
//  SmartBrief
//

import Foundation

/// One key point as the model writes it, without a time: models make times up.
nonisolated struct SummaryPoint: Codable, Hashable, Sendable {
    let title: String
    let detail: String
}
