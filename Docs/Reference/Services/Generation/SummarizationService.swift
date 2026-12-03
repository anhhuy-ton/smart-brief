import Foundation

nonisolated struct SummarizationService: Sendable {
    let provider: any LanguageModelProviding
    let estimator: any TokenEstimating

    @concurrent
    func summarize(_ segments: [TranscriptSegment], locale: Locale) async throws -> BriefSummary {
        let chunker = TranscriptChunker(
            tokenBudget: ChunkBudget.tokens(for: provider.capabilities),
            estimator: estimator
        )
        var parts: [ChunkSummary] = []
        for chunk in chunker.chunks(from: segments) {
            try Task.checkCancellation()
            parts.append(try await provider.generate(Prompts.chunkSummary(chunk, locale: locale), as: ChunkSummary.self))
        }
        return try await provider.generate(Prompts.finalSummary(parts, locale: locale), as: BriefSummary.self)
    }
}
