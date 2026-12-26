//
//  UnfinishedRecordingRow.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

/// A recording the app left behind when it closed.
struct UnfinishedRecordingRow: View {
    @Environment(\.msTheme) private var theme
    @State private var isConfirmingDiscard = false
    let recording: UnfinishedRecording
    let onSave: () -> Void
    let onContinue: () -> Void
    let onDiscard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.medium) {
            VStack(alignment: .leading, spacing: theme.spacing.extraSmall) {
                MSText("Your recording is safe", style: .title3)
                MSText(
                    "SmartBrief closed while recording on \(recording.session.startedAt.formatted(date: .abbreviated, time: .shortened)). \(RecordingTime.text(recording.duration)) is saved.",
                    style: .subheadline,
                    color: \.secondaryLabel
                )
            }
            MSButton("Transcribe", isFullWidth: true, action: onSave)
            HStack {
                MSButton("Keep recording", variant: .bordered, isFullWidth: true, action: onContinue)
                MSButton("Discard", variant: .bordered, role: .destructive, isFullWidth: true) { isConfirmingDiscard = true }
            }
        }
        .padding(.vertical, theme.spacing.small)
        // Without this, a tap anywhere in the list row triggers every button.
        .buttonStyle(.borderless)
        .confirmationDialog("Discard this recording?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button("Discard recording", role: .destructive, action: onDiscard)
        } message: {
            Text("The audio is deleted for good.")
        }
    }
}
