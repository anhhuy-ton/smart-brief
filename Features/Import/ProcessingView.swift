//
//  ProcessingView.swift
//  SmartBrief
//
//  "Preparing a brief": the steps of the running import, with cancel,
//  try again and close. Follows the Processing mockup; the Summarize step
//  comes in Phase 2.
//

import MoonStyle
import SwiftUI

struct ProcessingView: View {
    @Environment(\.msTheme) private var theme
    @ObservedObject var job: ImportJob
    let onCancel: () -> Void
    let onRetry: (UUID) -> Void
    let onClose: () -> Void

    private var stages: ProcessingStages {
        ProcessingStages(job.state)
    }

    var body: some View {
        List {
            if let details = job.details {
                Section {
                    VStack(alignment: .leading, spacing: theme.spacing.extraSmall) {
                        MSText(verbatim: details.title, style: .title3, weight: .semibold)
                        MSText(verbatim: subtitle(for: details), style: .subheadline, color: \.secondaryLabel)
                    }
                }
            }
            notice
            Section("Preparing your brief") {
                if stages.showsDownload {
                    ProcessingStageRow(title: "Download speech model", status: stages.download) {
                        if case .downloadingModel(let fraction) = job.state {
                            fractionBar(fraction)
                            MSText("Downloaded once, then kept on this iPhone.", style: .footnote, color: \.secondaryLabel)
                        }
                    }
                }
                ProcessingStageRow(title: "Extract audio", status: stages.extract)
                ProcessingStageRow(title: "Transcribe", status: stages.transcribe) {
                    if case .transcribing(let fraction, let duration) = job.state {
                        fractionBar(fraction)
                        MSText(verbatim: ProcessingStages.progressText(fraction: fraction, duration: duration), style: .footnote, color: \.secondaryLabel)
                            .monospacedDigit()
                    }
                }
            }
            actions
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Preparing a brief")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var notice: some View {
        switch job.state {
        case .failed(let failure, _, _):
            bannerSection(MSBanner("\(failure.message)", title: "Import stopped", tone: .destructive, systemImage: "exclamationmark.triangle.fill"))
        case .downloadingModel, .extracting, .transcribing:
            bannerSection(MSBanner("Keep SmartBrief open. The import stops if the app goes to the background.", tone: .info, systemImage: "iphone"))
        case .idle, .finished:
            EmptyView()
        }
    }

    @ViewBuilder
    private var actions: some View {
        if job.isRunning {
            Section {
                MSButton("Cancel import", variant: .bordered, role: .destructive, isFullWidth: true, action: onCancel)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        } else if case .failed(_, _, let briefID) = job.state {
            Section {
                VStack(spacing: theme.spacing.small) {
                    if let briefID {
                        MSButton("Try again", systemImage: "arrow.clockwise", isFullWidth: true) { onRetry(briefID) }
                    }
                    MSButton("Close", variant: .bordered, isFullWidth: true, action: onClose)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    private func bannerSection(_ banner: MSBanner) -> some View {
        Section {
            banner
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private func fractionBar(_ fraction: Double) -> some View {
        MSProgressBar(value: Int((fraction * 100).rounded()), total: 100)
    }

    private func subtitle(for details: ImportDetails) -> String {
        [details.source.importTitle, ImportLanguage.title(for: details.locale)].joined(separator: " · ")
    }
}
