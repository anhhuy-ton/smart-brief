//
//  LectureSummary.swift
//  SmartBrief
//
//  The summary saved with a Brief and shown on the Summary screen.
//

import Foundation

nonisolated struct LectureSummary: Codable, Hashable, Sendable {
    let title: String
    let sentence: String
    let points: [KeyPoint]
    /// The model refused a part of the lecture, so that part is missing here.
    let isPartial: Bool
}
