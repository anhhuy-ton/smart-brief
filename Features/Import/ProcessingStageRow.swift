//
//  ProcessingStageRow.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

struct ProcessingStageRow<Detail: View>: View {
    @Environment(\.msTheme) private var theme
    let title: LocalizedStringKey
    let status: ProcessingStageStatus
    @ViewBuilder let detail: () -> Detail

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.small) {
            HStack {
                MSText(title, weight: .medium)
                Spacer()
                statusLabel
            }
            if status == .running {
                detail()
            }
        }
        .padding(.vertical, theme.spacing.extraSmall)
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch status {
        case .waiting:
            MSText("Waiting", style: .subheadline, color: \.secondaryLabel)
        case .running:
            ProgressView()
        case .done:
            Label("Done", systemImage: "checkmark.circle.fill")
                .labelStyle(.titleAndIcon)
                .font(.subheadline)
                .msForeground(\.success)
        case .failed:
            Image(systemName: "xmark.circle.fill")
                .msForeground(\.destructive)
                .accessibilityLabel("Failed")
        }
    }
}

extension ProcessingStageRow where Detail == EmptyView {
    init(title: LocalizedStringKey, status: ProcessingStageStatus) {
        self.init(title: title, status: status) { EmptyView() }
    }
}
