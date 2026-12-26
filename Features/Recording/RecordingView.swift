//
//  RecordingView.swift
//  SmartBrief
//
//  The running recording: time, state and stop. The waveform and live
//  text from the mockup come in week 2 of Phase 1.
//

import MoonStyle
import SwiftUI

struct RecordingView: View {
    @Environment(\.msTheme) private var theme
    @Environment(\.openURL) private var openURL
    @ObservedObject var recorder: RecordingController
    let onStop: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: theme.spacing.large) {
            header
            Spacer()
            if case .failed(let failure) = recorder.state {
                failureView(failure)
            } else {
                clock
            }
            Spacer()
            footer
        }
        .padding(theme.spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .msBackground(\.background)
    }

    private var header: some View {
        HStack {
            Spacer()
            if let session = recorder.session, recorder.state != .saving {
                Menu {
                    Picker("Language", selection: language(of: session)) {
                        ForEach(ImportLanguage.allCases) { Text(verbatim: $0.title).tag($0) }
                    }
                } label: {
                    Label(ImportLanguage.title(for: session.locale), systemImage: "globe")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
            }
        }
        .frame(minHeight: 44)
    }

    private var clock: some View {
        VStack(spacing: theme.spacing.small) {
            Text(verbatim: RecordingTime.text(recorder.elapsed))
                .font(.system(size: 84, weight: .bold))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .accessibilityLabel("Recorded time")
                .accessibilityValue(RecordingTime.text(recorder.elapsed))
            status
        }
    }

    @ViewBuilder
    private var status: some View {
        switch recorder.state {
        case .recording:
            MSText("Recording", style: .headline, color: \.destructive)
        case .interrupted:
            MSText("Paused by a call or another app", style: .headline, color: \.warning)
            MSButton("Keep recording", systemImage: "mic.fill", variant: .bordered) { recorder.resume() }
        case .saving:
            HStack(spacing: theme.spacing.small) {
                ProgressView()
                MSText("Saving", style: .headline, color: \.secondaryLabel)
            }
        case .idle, .starting, .failed:
            MSText("Starting", style: .headline, color: \.secondaryLabel)
        }
    }

    private func failureView(_ failure: RecordingFailure) -> some View {
        VStack(spacing: theme.spacing.medium) {
            MSText(verbatim: failure.title, style: .title2)
            MSText(verbatim: failure.message, color: \.secondaryLabel)
            if failure.hasAudio {
                MSButton(failure == .saveFailed ? "Try again" : "Save and transcribe", isFullWidth: true, action: onStop)
            } else if failure == .microphoneDenied {
                MSButton("Open Settings", isFullWidth: true) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            MSButton("Close", variant: .bordered, isFullWidth: true, action: onClose)
        }
        .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private var footer: some View {
        switch recorder.state {
        case .recording, .interrupted:
            VStack(spacing: theme.spacing.medium) {
                Button(action: onStop) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .msForeground(\.destructive)
                        .frame(width: 36, height: 36)
                        .frame(width: 92, height: 92)
                        .overlay(Circle().strokeBorder(.quaternary, lineWidth: 4))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop and transcribe")

                if recorder.isSpaceLow {
                    MSText("Storage is running low. Recording stops before it is full.", style: .subheadline, color: \.warning)
                } else {
                    MSText("Lock your phone. It keeps recording.", style: .subheadline, color: \.secondaryLabel)
                }
            }
            .multilineTextAlignment(.center)
        case .idle, .starting, .saving, .failed:
            EmptyView()
        }
    }

    private func language(of session: RecordingSession) -> Binding<ImportLanguage> {
        Binding {
            ImportLanguage(rawValue: session.locale.language.languageCode?.identifier ?? "") ?? .deviceDefault
        } set: { language in
            ImportLanguage.lastRecorded = language
            recorder.setLocale(language.locale)
        }
    }
}
