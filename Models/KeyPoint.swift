//
//  KeyPoint.swift
//  SmartBrief
//

import Foundation

nonisolated struct KeyPoint: Codable, Hashable, Sendable {
    let title: String
    let detail: String
    /// Where the lecture talks about it, in seconds. Nil when the transcript has no clear match.
    let start: TimeInterval?
}
