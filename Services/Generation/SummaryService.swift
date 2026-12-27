//
//  SummaryService.swift
//  SmartBrief
//
//  Summarizes a transcribed Brief and saves the result on it.
//

import Foundation
import SwiftData

@MainActor
final class SummaryService {
    private let provider: any LanguageModelProviding
    private let summarizer: SummarizationService
    private let context: ModelContext

    init(provider: any LanguageModelProviding, context: ModelContext) {
        self.provider = provider
        self.context = context
        summarizer = SummarizationService(provider: provider, estimator: CharacterTokenEstimator())
    }

    /// Never throws: a Brief without a summary is still useful, so the reason is saved on it instead.
    /// An earlier summary stays until a new one replaces it.
    func summarize(_ brief: Brief, onProgress: @escaping @MainActor @Sendable (Double) -> Void = { _ in }) async {
        brief.summaryFailure = nil
        do {
            try await checkAvailability(for: brief.locale)
            let segments = brief.orderedSegments.map { TranscriptSegment(text: $0.text, start: $0.start, end: $0.end) }
            let summary = try await summarizer.summarize(segments, locale: brief.locale) { await onProgress($0) }
            try Task.checkCancellation()
            nameRecording(brief, after: summary)
            brief.summary = summary
        } catch {
            if Task.isCancelled {
                // Engines report this in their own ways. Someone who stops a new summary still has the earlier one.
                brief.summaryFailure = brief.summary == nil ? .cancelled : nil
            } else {
                brief.summaryFailure = SummaryFailure(error)
            }
        }
        try? context.save()
    }

    private func checkAvailability(for locale: Locale) async throws {
        switch await provider.availability(for: locale) {
        case .available: return
        case .needsDownload: throw AIError.unavailable(reason: .modelNotReady)
        case .unavailable(let reason): throw AIError.unavailable(reason: reason)
        }
    }

    /// A recording starts out named after its date. Imported files keep the name the user knows.
    private func nameRecording(_ brief: Brief, after summary: LectureSummary) {
        guard brief.source == .recording, brief.summary == nil, !summary.title.isEmpty else { return }
        brief.title = summary.title
    }
}
