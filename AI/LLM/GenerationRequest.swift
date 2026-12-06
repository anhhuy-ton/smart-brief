//
//  GenerationRequest.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct GenerationRequest: Sendable {
    var instructions: String
    var prompt: String
    var temperature: Double?
    var maximumResponseTokens: Int?
    
    init(instructions: String, prompt: String, temperature: Double? = nil, maximumResponseTokens: Int? = nil) {
        self.instructions = instructions
        self.prompt = prompt
        self.temperature = temperature
        self.maximumResponseTokens = maximumResponseTokens
    }
}
