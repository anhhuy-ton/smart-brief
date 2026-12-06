//
//  TranscriptChunk.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct TranscriptChunk: Sendable, Hashable {
    let index: Int
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}
