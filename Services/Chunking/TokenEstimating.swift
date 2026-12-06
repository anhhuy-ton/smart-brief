//
//  TokenEstimating.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated protocol TokenEstimating: Sendable {
    
    func estimatedTokens(in text: String) -> Int
}
