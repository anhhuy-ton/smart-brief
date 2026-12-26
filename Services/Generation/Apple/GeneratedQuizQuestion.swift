//
//  GeneratedQuizQuestion.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import FoundationModels

@Generable
nonisolated struct GeneratedQuizQuestion {
    
    var prompt: String
    
    @Guide(description: "Four answer options, exactly one correct", .count(4))
    var options: [String]
    
    @Guide(description: "Index of the correct option", .range(0...3))
    var correctOptionIndex: Int
    
    @Guide(description: "Why the correct option is right, in one or two sentences")
    var explanation: String
}
