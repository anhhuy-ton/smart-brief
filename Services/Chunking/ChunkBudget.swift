//
//  ChunkBudget.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated enum ChunkBudget {
    static func tokens(
        for capabilities: ModelCapabilities,
        instructionTokens: Int = 300,
        responseTokens: Int = 800,
        safetyMargin: Int = 300
    ) -> Int {
        capabilities.contextWindowTokens - instructionTokens - responseTokens - safetyMargin
    }
}
