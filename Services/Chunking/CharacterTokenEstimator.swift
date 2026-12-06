//
//  CharactorTokenEstimator.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct CharacterTokenEstimator: TokenEstimating {
    let charactersPerToken: Double
    
    init(charactersPerToken: Double = 3.0) {
        self.charactersPerToken = charactersPerToken
    }
    
    func estimatedTokens(in text: String) -> Int {
        Int((Double(text.count) / charactersPerToken).rounded(.up))
    }
}
