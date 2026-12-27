//
//  TranscriptView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftData
import SwiftUI

struct TranscriptView: View {
    @Query private var briefs: [Brief]
    @ObservedObject var importJob: ImportJob
    private let player: AudioPlayer
    private let start: TimeInterval?
    let onRetry: () -> Void

    init(briefID: UUID, start: TimeInterval?, player: AudioPlayer, importJob: ImportJob, onRetry: @escaping () -> Void) {
        _briefs = Query(filter: #Predicate<Brief> { $0.id == briefID })
        self.start = start
        self.player = player
        self.importJob = importJob
        self.onRetry = onRetry
    }

    var body: some View {
        Group {
            if let brief = briefs.first {
                content(for: brief)
            } else {
                ADEmptyState(systemImage: "questionmark.folder", title: "Brief not found")
            }
        }
        .adBackground(\.background)
        .navigationTitle(briefs.first?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func content(for brief: Brief) -> some View {
        if brief.status == .failed {
            ADEmptyState(
                systemImage: "exclamationmark.triangle",
                title: "Transcription stopped",
                message: "\(brief.failure?.message ?? String(localized: "Something went wrong."))",
                action: importJob.isRunning ? nil : ADButtonAction("Try again", handler: onRetry)
            )
        } else if brief.orderedSegments.isEmpty {
            ADEmptyState(
                systemImage: "text.alignleft",
                title: "No transcript yet",
                message: "The transcript appears here once it is ready."
            )
        } else {
            TranscriptList(segments: brief.orderedSegments, start: start, player: player)
                .safeAreaInset(edge: .bottom, spacing: 0) { AudioPlayerBar(player: player) }
                .task(id: brief.audioFileName) { player.load(brief.audioFileName, title: brief.title, at: start ?? 0) }
                .onDisappear { player.stop() }
        }
    }
}
