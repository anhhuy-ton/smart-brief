//
//  ProcessingView.swift
//  SmartBrief
//
//  "Preparing a brief": the steps of the running import, with cancel,
//  try again and close.
//

import AtlasDesign
import SwiftUI

struct ProcessingView: View {
    @Environment(\.adTheme) private var theme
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
                        ADText(verbatim: details.title, style: .title3, weight: .semibold)
                        ADText(verbatim: subtitle(for: details), style: .subheadline, color: \.secondaryLabel)
                    }
                }
            }
            notice
            Section {
                if stages.showsDownload {
                    ProcessingStageRow(title: "Download speech model", status: stages.download) {
                        if case .downloadingModel(let fraction) = job.state {
                            fractionBar(fraction)
                            ADText("Downloaded once, then kept on this iPhone.", style: .footnote, color: \.secondaryLabel)
                        }
                    }
                }
                ProcessingStageRow(title: "Extract audio", status: stages.extract)
                ProcessingStageRow(title: "Transcribe", status: stages.transcribe) {
                    if case .transcribing(let fraction, let duration) = job.state {
                        fractionBar(fraction)
                        ADText(verbatim: ProcessingStages.progressText(fraction: fraction, duration: duration), style: .footnote, color: \.secondaryLabel)
                            .monospacedDigit()
                    }
                }
                ProcessingStageRow(title: "Pick the key points", status: stages.summarize) {
                    if case .summarizing(let fraction) = job.state {
                        fractionBar(fraction)
                    }
                }
            } header: {
                Text("Preparing your brief")
            } footer: {
                actions
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Preparing a brief")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var notice: some View {
        switch job.state {
        case .failed(let failure, _, _):
            bannerSection(ADBanner("\(failure.message)", title: "Import stopped", tone: .destructive, systemImage: "exclamationmark.triangle.fill"))
        case .downloadingModel, .extracting, .transcribing, .summarizing:
            bannerSection(ADBanner("Keep SmartBrief open. The import stops if the app goes to the background.", tone: .info, systemImage: "iphone"))
        case .idle, .finished:
            EmptyView()
        }
    }

    /// Sits in the footer because the list clips its rows to the section's corner radius, which cuts the buttons' corners.
    private var actions: some View {
        VStack(spacing: theme.spacing.small) {
            if job.isRunning {
                ADButton("Cancel import", variant: .bordered, role: .destructive, isFullWidth: true, action: onCancel)
            } else if case .failed(_, _, let briefID) = job.state {
                if let briefID {
                    ADButton("Try again", systemImage: "arrow.clockwise", isFullWidth: true) { onRetry(briefID) }
                }
                ADButton("Close", variant: .bordered, isFullWidth: true, action: onClose)
            }
        }
        .padding(.top)
        .listRowInsets(EdgeInsets())
    }

    private func bannerSection(_ banner: ADBanner) -> some View {
        Section {
            banner
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private func fractionBar(_ fraction: Double) -> some View {
        ADProgressBar(value: Int((fraction * 100).rounded()), total: 100)
    }

    private func subtitle(for details: ImportDetails) -> String {
        [details.source.importTitle, SpeechLanguage.title(for: details.locale)].joined(separator: " · ")
    }
}
