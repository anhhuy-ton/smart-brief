//
//  TranscriptSegment.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation

nonisolated struct TranscriptSegment: Sendable, Codable {
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}
