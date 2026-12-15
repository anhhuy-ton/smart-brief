//
//  TranscriptView.swift
//  SmartBrief
//

import MoonStyle
import SwiftData
import SwiftUI

struct TranscriptView: View {
    @Query private var briefs: [Brief]
    @ObservedObject var importJob: ImportJob
    let onRetry: () -> Void

    init(briefID: UUID, importJob: ImportJob, onRetry: @escaping () -> Void) {
        _briefs = Query(filter: #Predicate<Brief> { $0.id == briefID })
        self.importJob = importJob
        self.onRetry = onRetry
    }

    var body: some View {
        Group {
            if let brief = briefs.first {
                content(for: brief)
            } else {
                MSEmptyState(systemImage: "questionmark.folder", title: "Brief not found")
            }
        }
        .navigationTitle(briefs.first?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func content(for brief: Brief) -> some View {
        if brief.status == .failed {
            MSEmptyState(
                systemImage: "exclamationmark.triangle",
                title: "Transcription stopped",
                message: "\(brief.failure?.message ?? String(localized: "Something went wrong."))",
                action: importJob.isRunning ? nil : MSButtonAction("Try again", handler: onRetry)
            )
        } else if brief.orderedSegments.isEmpty {
            MSEmptyState(
                systemImage: "text.alignleft",
                title: "No transcript yet",
                message: "The transcript appears here once it is ready."
            )
        } else {
            List(brief.orderedSegments) { segment in
                TranscriptSegmentRow(segment: segment)
            }
            .listStyle(.plain)
        }
    }
}
