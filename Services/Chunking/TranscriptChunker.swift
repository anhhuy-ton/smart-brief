//
//  TranscriptChunker.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation
import NaturalLanguage


nonisolated final class TranscriptChunker: Sendable {
    let tokenBudget: Int
    let estimator: any TokenEstimating
    
    init(tokenBudget: Int, estimator: any TokenEstimating) {
        self.tokenBudget = tokenBudget
        self.estimator = estimator
    }
    
    func chunks(from segments: [TranscriptSegment]) -> [TranscriptChunk] {
        var chunks = [TranscriptChunk]()
        var pending = [TranscriptSegment]()
        var pendingTokens = 0
        
        for segment in segments.flatMap(splitIfTooLarge) {
            let tokens = estimator.estimatedTokens(in: segment.text)
            
            if pendingTokens + tokens > tokenBudget, !pending.isEmpty {
                chunks.append(makeChunk(from: pending, index: chunks.count))
                pending.removeAll()
                pendingTokens = 0
            }
            
            pending.append(segment)
            pendingTokens += tokens
        }
        
        if !pending.isEmpty {
            chunks.append(makeChunk(from: pending, index: chunks.count))
        }
        
        return chunks
    }
    
    private func splitIfTooLarge(_ segment: TranscriptSegment) -> [TranscriptSegment] {
        guard estimator.estimatedTokens(in: segment.text) > tokenBudget else {
            return [segment]
        }
        let tokenizer = NLTokenizer.init(unit: .sentence)
        tokenizer.string = segment.text
        
        let senteneces = tokenizer
            .tokens(for: segment.text.startIndex..<segment.text.endIndex)
            .map { String(segment.text[$0] )}
        let step = (segment.end - segment.start) / Double(max(senteneces.count, 1))
        
        return senteneces.enumerated().map { offset, sentence in
            TranscriptSegment(text: sentence, start: segment.start + step * Double(offset), end: segment.start + step * Double(offset + 1))
        }
    }
    
    private func makeChunk(from segments: [TranscriptSegment], index: Int) -> TranscriptChunk {
        TranscriptChunk(index: index, text: segments.map(\.text).joined(separator: " "), start: segments.first?.start ?? 0, end: segments.last?.end ?? 0)
    }
    
}
