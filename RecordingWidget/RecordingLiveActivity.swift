//
//  RecordingLiveActivity.swift
//  RecordingWidget
//

import ActivityKit
import AppIntents
import AtlasDesign
import SwiftUI
import WidgetKit

struct RecordingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RecordingActivityAttributes.self) { context in
            HStack(spacing: 14) {
                RecordingSummary(state: context.state, isStale: context.isStale)
                Spacer(minLength: 0)
                StopButton(state: context.state, isStale: context.isStale)
            }
            .padding(18)
            .fontDesign(.rounded)
            .foregroundStyle(.white)
            .darkTheme()
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    RecordingSummary(state: context.state, isStale: context.isStale)
                        .fontDesign(.rounded)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.leading, 8)
                        .darkTheme()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    StopButton(state: context.state, isStale: context.isStale)
                        .frame(maxHeight: .infinity)
                        .padding(.trailing, 8)
                        .darkTheme()
                }
            } compactLeading: {
                PhaseIcon(state: context.state, isStale: context.isStale)
                    .darkTheme()
            } compactTrailing: {
                if context.state.isRunning(isStale: context.isStale) {
                    Clock(state: context.state)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .adForeground(\.tint)
                        .frame(maxWidth: 56)
                        .darkTheme()
                }
            } minimal: {
                PhaseIcon(state: context.state, isStale: context.isStale)
                    .darkTheme()
            }
            .keylineTint(ADTheme.midnight.tint)
        }
    }
}

private struct RecordingSummary: View {
    let state: RecordingActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            if state.isRunning(isStale: isStale) {
                Clock(state: state)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
            } else {
                Text(message)
                    .font(.title3.weight(.bold))
            }
        }
    }

    private var title: LocalizedStringKey {
        if isStale { return "Recording lecture" }
        return switch state.phase {
        case .recording: "Recording lecture"
        case .paused: "Paused by a call or another app"
        case .saving: "Saving"
        case .saved: "Recording saved"
        case .stopped: "Recording stopped"
        }
    }

    private var message: LocalizedStringKey {
        if isStale { return "Open SmartBrief to check" }
        return switch state.phase {
        case .recording, .saving: "\(savedTime)"
        case .paused: "Open to keep recording"
        case .saved: "Open to transcribe \(savedTime)"
        case .stopped: "\(savedTime) is saved"
        }
    }

    private var savedTime: String {
        Duration.seconds(state.elapsed.rounded(.down)).formatted(
            state.elapsed < 3600 ? .time(pattern: .minuteSecond(padMinuteToLength: 2)) : .time(pattern: .hourMinuteSecond)
        )
    }
}

private struct Clock: View {
    let state: RecordingActivityAttributes.ContentState

    var body: some View {
        // Counts by itself between updates.
        Text(timerInterval: state.clockStart...state.clockEnd, countsDown: false)
            .monospacedDigit()
            .lineLimit(1)
    }
}

private struct StopButton: View {
    @Environment(\.adColors) private var colors
    let state: RecordingActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if !isStale, state.phase == .recording || state.phase == .paused {
            Button(intent: StopRecordingIntent()) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(colors.destructive)
                    .frame(width: 21, height: 21)
                    .frame(width: 56, height: 56)
                    .background(colors.destructiveFill, in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop recording")
        } else {
            PhaseIcon(state: state, isStale: isStale)
                .font(.title2.weight(.semibold))
                .frame(width: 56, height: 56)
        }
    }
}

private struct PhaseIcon: View {
    let state: RecordingActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if isStale {
            Image(systemName: "questionmark").adForeground(\.warning)
        } else {
            switch state.phase {
            case .recording: Image(systemName: "waveform").adForeground(\.tint)
            case .paused: Image(systemName: "pause.fill").adForeground(\.warning)
            case .saving: Image(systemName: "arrow.down.to.line").adForeground(\.tint)
            case .saved: Image(systemName: "checkmark").adForeground(\.success)
            case .stopped: Image(systemName: "exclamationmark.triangle.fill").adForeground(\.warning)
            }
        }
    }
}

private extension View {
    /// The Live Activity is black even when the phone is in light mode.
    func darkTheme() -> some View {
        adTheme(.midnight).environment(\.colorScheme, .dark)
    }
}

private extension RecordingActivityAttributes.ContentState {
    func isRunning(isStale: Bool) -> Bool {
        phase == .recording && !isStale
    }
}
