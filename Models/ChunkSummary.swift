//
//  ChunkSummary.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct ChunkSummary: StructuredOutput, Hashable {
    let keyPoints: [String]
    let keyTerms: [String]
}
