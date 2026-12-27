//
//  GeneratedSolution.swift
//  SmartBrief
//

import FoundationModels

@Generable
nonisolated struct GeneratedSolution {
    @Guide(description: "Numbers of all options that correctly answer the question", .count(1...4), .element(.range(1...4)))
    var rightOptions: [Int]
}
