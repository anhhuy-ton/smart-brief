//
//  SummarizationService.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct SummarizationService: Sendable {
    
    let provider: any LanguageModelProviding
    let estimator: any TokenEstimating
    
    @concurrent
    func summarize(_ segments: [TranscriptSegment], locale: Locale) async throws -> BriefSummary {
        guard !segments.isEmpty else { throw AIError.emptyTranscript }
        
        let chunker = TranscriptChunker(tokenBudget: ChunkBudget.tokens(for: provider.capabilities), estimator: estimator)
        var parts: [ChunkSummary] = []
        
        for chunk in chunker.chunks(from: segments) {
            try Task.checkCancellation()
            let request = Prompts.chunkSummary(chunk, locale: locale)
            parts.append(try await provider.generate(request, as: ChunkSummary.self))
        }
        
        try Task.checkCancellation()
        return try await provider.generate(Prompts.finalSummary(parts, locale: locale), as: BriefSummary.self)
    }
}
