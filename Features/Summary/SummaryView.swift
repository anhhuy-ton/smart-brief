//
//  SummaryView.swift
//  SmartBrief
//
//  The first screen of a finished Brief: one sentence and a few key points.
//  Without a summary it says why, and offers to make one.
//

import AtlasDesign
import SwiftData
import SwiftUI

struct SummaryView: View {
    @Environment(\.adTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var briefs: [Brief]
    @State private var shownPoints = 0
    @ObservedObject var importJob: ImportJob
    let onSummarize: () -> Void
    /// The time to open the transcript at, or nil for its beginning.
    let onShowTranscript: (TimeInterval?) -> Void
    let onQuiz: () -> Void

    init(
        briefID: UUID,
        importJob: ImportJob,
        onSummarize: @escaping () -> Void,
        onShowTranscript: @escaping (TimeInterval?) -> Void,
        onQuiz: @escaping () -> Void
    ) {
        _briefs = Query(filter: #Predicate<Brief> { $0.id == briefID })
        self.importJob = importJob
        self.onSummarize = onSummarize
        self.onShowTranscript = onShowTranscript
        self.onQuiz = onQuiz
    }

    var body: some View {
        Group {
            if let brief = briefs.first {
                content(for: brief)
                    .toolbar { toolbar(for: brief) }
            } else {
                ADEmptyState(systemImage: "questionmark.folder", title: "Brief not found")
            }
        }
        .adBackground(\.groupedBackground)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func content(for brief: Brief) -> some View {
        if case .summarizing(let fraction) = importJob.state, importJob.runningBriefID == brief.id {
            progress(fraction)
        } else if let summary = brief.summary {
            page(for: summary, of: brief)
        } else {
            missing(brief.summaryFailure)
        }
    }

    private func page(for summary: LectureSummary, of brief: Brief) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.spacing.large) {
                VStack(alignment: .leading, spacing: theme.spacing.small) {
                    ADText(verbatim: subtitle(for: brief), style: .subheadline, color: \.secondaryLabel)
                    ADText(verbatim: summary.sentence, style: .title2, weight: .bold)
                        .accessibilityAddTraits(.isHeader)
                }
                if let failure = brief.summaryFailure {
                    ADBanner("\(failure.message)", title: "The new summary did not work", tone: .warning, systemImage: "exclamationmark.triangle.fill")
                }
                VStack(spacing: theme.spacing.small) {
                    ForEach(Array(summary.points.enumerated()), id: \.offset) { index, point in
                        KeyPointCard(number: index + 1, point: point) { onShowTranscript(point.start) }
                            .opacity(index < shownPoints ? 1 : 0)
                            .offset(y: index < shownPoints || reduceMotion ? 0 : 16)
                    }
                }
                VStack(spacing: theme.spacing.small) {
                    ADButton("Quiz yourself", systemImage: "checklist", isFullWidth: true, action: onQuiz)
                        .controlSize(.large)
                    if let last = brief.quiz?.attempts.last {
                        ADText("Last score: \(last.score)", style: .footnote, color: \.secondaryLabel)
                    }
                }
                .frame(maxWidth: .infinity)
                if summary.isPartial {
                    ADText("Apple Intelligence declined to read a part of this lecture, so that part is missing here.", style: .footnote, color: \.secondaryLabel)
                }
                ADText("Written by AI from the transcript. Check anything important.", style: .footnote, color: \.secondaryLabel)
            }
            .padding()
        }
        .navigationTitle(brief.title)
        .task(id: summary) { await showPoints(summary.points.count) }
    }

    private func progress(_ fraction: Double) -> some View {
        VStack(spacing: theme.spacing.medium) {
            ADIcon(systemName: "sparkles", textStyle: .largeTitle, color: \.tint)
            ADText("Picking the key points", style: .title3, weight: .semibold)
            ADProgressBar(value: Int((fraction * 100).rounded()), total: 100)
            ADText("Keep SmartBrief open until this is done.", style: .footnote, color: \.secondaryLabel)
            ADButton("Stop", variant: .bordered) { importJob.cancel() }
        }
        .padding(theme.spacing.extraLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func missing(_ failure: SummaryFailure?) -> some View {
        VStack {
            if let failure {
                ADEmptyState(
                    systemImage: "sparkles",
                    title: "No summary",
                    message: "\(failure.message)",
                    action: failure.canRetry && !importJob.isRunning ? ADButtonAction("Try again", handler: onSummarize) : nil
                )
            } else {
                ADEmptyState(
                    systemImage: "sparkles",
                    title: "No summary yet",
                    message: "Get the main idea and key points of this lecture in one minute.",
                    action: importJob.isRunning ? nil : ADButtonAction("Summarize", handler: onSummarize)
                )
            }
            ADButton("Read the transcript", variant: .plain) { onShowTranscript(nil) }
                .padding(.bottom)
        }
    }

    @ToolbarContentBuilder
    private func toolbar(for brief: Brief) -> some ToolbarContent {
        if let summary = brief.summary, importJob.runningBriefID != brief.id {
            ToolbarItem(placement: .primaryAction) {
                Button { onShowTranscript(nil) } label: { Label("Transcript", systemImage: "text.alignleft") }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    ShareLink(item: summary.sharedText)
                    Button("Summarize again", systemImage: "arrow.clockwise", action: onSummarize)
                        .disabled(importJob.isRunning)
                } label: {
                    Label("More", systemImage: "ellipsis")
                }
            }
        }
    }

    /// The cards arrive one after another, once per summary.
    private func showPoints(_ count: Int) async {
        guard shownPoints == 0 else {
            shownPoints = count
            return
        }
        for shown in 1...max(count, 1) {
            withAnimation(theme.motion.animation(\.playful, reduceMotion: reduceMotion)) { shownPoints = shown }
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 120))
        }
        shownPoints = count
    }

    private func subtitle(for brief: Brief) -> String {
        let length = Duration.seconds(brief.duration).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2))
        return "\(brief.createdAt.formatted(date: .abbreviated, time: .omitted)) · \(length)"
    }
}
