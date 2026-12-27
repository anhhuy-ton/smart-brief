//
//  SummarizationService.swift
//  SmartBrief
//
//  Created by Huy Ton on 6/12/26.
//

import Foundation

nonisolated struct SummarizationService: Sendable {
    /// Below this a part is too short to be worth summarizing.
    private static let smallestBudget = 500

    let provider: any LanguageModelProviding
    let estimator: any TokenEstimating

    /// `onProgress` reports the share of the work done, from 0 to 1.
    @concurrent
    func summarize(
        _ segments: [TranscriptSegment],
        locale: Locale,
        onProgress: @Sendable (Double) async -> Void = { _ in }
    ) async throws -> LectureSummary {
        guard !segments.isEmpty else { throw AIError.emptyTranscript }
        // The system reports no room at all while the model is still loading after a restart.
        guard provider.capabilities.contextWindowTokens > 0 else { throw AIError.unavailable(reason: .modelNotReady) }

        var budget = ChunkBudget.tokens(for: provider.capabilities)
        while true {
            do {
                return try await summarize(segments, locale: locale, budget: budget, onProgress: onProgress)
            } catch AIError.contextWindowExceeded where budget / 2 >= Self.smallestBudget {
                // The token count is an estimate, so a part can turn out too long.
                budget /= 2
            }
        }
    }

    private func summarize(
        _ segments: [TranscriptSegment],
        locale: Locale,
        budget: Int,
        onProgress: @Sendable (Double) async -> Void
    ) async throws -> LectureSummary {
        let chunks = TranscriptChunker(tokenBudget: budget, estimator: estimator).chunks(from: segments)
        let steps = Double(chunks.count + 1)
        var notes: [ChunkSummary] = []
        var timedNotes: [TranscriptSegment] = []

        for chunk in chunks {
            try Task.checkCancellation()
            do {
                let note = try await generate(Prompts.chunkSummary(chunk, locale: locale), as: ChunkSummary.self)
                notes.append(note)
                timedNotes += Self.timed(note, in: segments.filter { $0.start >= chunk.start && $0.start < chunk.end })
            } catch AIError.contentBlocked {
                // One sensitive passage must not cost the student the whole summary.
            }
            await onProgress(Double(chunk.index + 1) / steps)
        }
        guard !notes.isEmpty else { throw AIError.contentBlocked }

        try Task.checkCancellation()
        let result = try await generate(Prompts.finalSummary(notes, locale: locale), as: BriefSummary.self)
        await onProgress(1)

        // The final points reword the notes, and the notes stay closer to what was said.
        let spoken = KeyPointLocator(segments: segments)
        let written = KeyPointLocator(segments: timedNotes, passageLength: 0)
        let points = result.keyPoints.map {
            let text = "\($0.title) \($0.detail)"
            return KeyPoint(title: $0.title, detail: $0.detail, start: spoken.start(of: text) ?? written.start(of: text))
        }
        return LectureSummary(
            title: result.title,
            sentence: result.oneLineSummary,
            points: Self.inLectureOrder(points),
            isPartial: notes.count < chunks.count
        )
    }

    private static func timed(_ note: ChunkSummary, in segments: [TranscriptSegment]) -> [TranscriptSegment] {
        let locator = KeyPointLocator(segments: segments)
        return note.keyPoints.compactMap { point in
            locator.start(of: point).map { TranscriptSegment(text: point, start: $0, end: $0) }
        }
    }

    /// The model does not always keep the order. A point without a time stays where the model put it.
    private static func inLectureOrder(_ points: [KeyPoint]) -> [KeyPoint] {
        var timed = points.filter { $0.start != nil }.sorted { $0.start ?? 0 < $1.start ?? 0 }.makeIterator()
        return points.map { $0.start == nil ? $0 : timed.next() ?? $0 }
    }

    /// An answer cut off by the length limit is unreadable. A second try, a little more random, usually works.
    private func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output {
        do {
            return try await provider.generate(request, as: type)
        } catch AIError.invalidOutput {
            var retry = request
            retry.temperature = 0.7
            return try await provider.generate(retry, as: type)
        }
    }
}
