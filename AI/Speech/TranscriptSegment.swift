//
//  TranscriptSegment.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import Foundation

struct TranscriptSegment: Codable {
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}
