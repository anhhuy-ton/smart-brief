//
//  RecordingView.swift
//  SmartBrief
//
//  The running recording: time, waveform, live text and stop.
//  Always dark, so it stays discreet in class and saves power.
//

import MoonStyle
import SwiftUI

struct RecordingView: View {
    @Environment(\.msTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var recorder: RecordingController
    @ObservedObject var liveTranscript: LiveTranscript
    let onStop: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: theme.spacing.large) {
            header
            if case .failed(let failure) = recorder.state {
                Spacer()
                failureView(failure)
                Spacer()
            } else {
                clock
                WaveformView(loudness: recorder.loudness, isPaused: recorder.state != .recording)
                    .frame(minHeight: 32, maxHeight: 140)
                if recorder.state == .interrupted {
                    interruption
                } else {
                    liveText
                }
            }
            footer
        }
        .padding(theme.spacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .msBackground(\.background)
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
        .sensoryFeedback(trigger: recorder.state) { old, new in
            switch (old, new) {
            case (.starting, .recording): .impact(weight: .medium)
            case (_, .saving): .success
            case (_, .failed): .error
            default: nil
            }
        }
        // Stops by itself when the phone is locked, the app is left or the screen closes.
        .task(id: liveTextLocale) {
            if let locale = liveTextLocale { await liveTranscript.run(locale: locale) }
        }
    }

    private var liveTextLocale: Locale? {
        guard scenePhase == .active, recorder.state == .recording else { return nil }
        return recorder.session?.locale
    }

    private var header: some View {
        HStack {
            status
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

    @ViewBuilder
    private var status: some View {
        switch recorder.state {
        case .recording:
            HStack(spacing: theme.spacing.small) {
                Circle().msForeground(\.destructive).frame(width: 10, height: 10)
                MSText("Recording", style: .headline)
            }
        case .interrupted:
            MSText("Paused", style: .headline, color: \.warning)
        case .saving:
            HStack(spacing: theme.spacing.small) {
                ProgressView()
                MSText("Saving", style: .headline, color: \.secondaryLabel)
            }
        case .idle, .starting:
            MSText("Starting", style: .headline, color: \.secondaryLabel)
        case .failed:
            EmptyView()
        }
    }

    private var clock: some View {
        Text(verbatim: RecordingTime.text(recorder.elapsed))
            .font(.system(size: 84, weight: .bold))
            .monospacedDigit()
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .accessibilityLabel("Recorded time")
            .accessibilityValue(RecordingTime.text(recorder.elapsed))
    }

    private var interruption: some View {
        VStack(spacing: theme.spacing.medium) {
            MSText("A call or another app is using the microphone. Everything so far is saved.", color: \.secondaryLabel)
            MSButton("Keep recording", systemImage: "mic.fill", variant: .bordered) { recorder.resume() }
        }
        .multilineTextAlignment(.center)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var liveText: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.spacing.small) {
                ForEach(Array(liveTranscript.settled.enumerated()), id: \.offset) { _, sentence in
                    MSText(verbatim: sentence, style: .title3, color: \.secondaryLabel)
                }
                if !liveTranscript.current.isEmpty {
                    MSText(verbatim: liveTranscript.current, style: .title3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.top, for: .alignment)
        .frame(maxHeight: .infinity)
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
                    Label("Lock your phone. It keeps recording.", systemImage: "lock")
                        .font(.subheadline)
                        .msForeground(\.secondaryLabel)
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
