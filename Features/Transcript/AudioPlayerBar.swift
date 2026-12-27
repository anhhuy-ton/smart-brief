//
//  AudioPlayerBar.swift
//  SmartBrief
//
//  Controls for the audio of a Brief, or why there is none.
//

import AtlasDesign
import SwiftUI

struct AudioPlayerBar: View {
    @Environment(\.adTheme) private var theme
    @ObservedObject var player: AudioPlayer
    /// Set while the thumb is dragged, so the audio jumps once, at the end.
    @State private var draggedTime: TimeInterval?

    var body: some View {
        Group {
            switch player.availability {
            case .ready: controls
            case .deleted: unavailable("The audio was deleted to free up space. The transcript is still here.")
            case .unreadable: unavailable("The audio file is missing or damaged. The transcript is still here.")
            case nil: EmptyView()
            }
        }
        .padding(.horizontal, theme.spacing.large)
        .padding(.vertical, theme.spacing.medium)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private var controls: some View {
        VStack(spacing: theme.spacing.small) {
            Slider(value: sliderTime, in: 0...max(player.duration, 1)) { isDragging in
                guard !isDragging, let time = draggedTime else { return }
                player.seek(to: time)
                draggedTime = nil
            }
            .tint(Midnight.violet)
            .accessibilityLabel("Position")
            .accessibilityValue(RecordingTime.text(shownTime))
            HStack {
                timeText(RecordingTime.text(shownTime))
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: theme.spacing.large) {
                    button("Back 15 seconds", systemImage: "gobackward.15", font: .title2) { player.skip(-NowPlaying.skipInterval) }
                    button(
                        player.isPlaying ? "Pause" : "Play",
                        systemImage: player.isPlaying ? "pause.circle.fill" : "play.circle.fill",
                        font: .system(size: 48)
                    ) {
                        player.isPlaying ? player.pause() : player.play()
                    }
                    button("Forward 15 seconds", systemImage: "goforward.15", font: .title2) { player.skip(NowPlaying.skipInterval) }
                }
                timeText("-" + RecordingTime.text(player.duration - shownTime))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private var shownTime: TimeInterval {
        draggedTime ?? player.currentTime
    }

    private var sliderTime: Binding<TimeInterval> {
        Binding { shownTime } set: { draggedTime = $0 }
    }

    private func timeText(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.footnote)
            .monospacedDigit()
            .adForeground(\.secondaryLabel)
            .accessibilityHidden(true)
    }

    private func button(_ title: LocalizedStringKey, systemImage: String, font: Font, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(font)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Midnight.violet)
        .accessibilityLabel(title)
    }

    private func unavailable(_ reason: LocalizedStringKey) -> some View {
        HStack(spacing: theme.spacing.medium) {
            ADIcon(systemName: "speaker.slash.fill", textStyle: .title3)
            VStack(alignment: .leading, spacing: theme.spacing.extraSmall) {
                ADText("Audio not available", style: .headline)
                ADText(reason, style: .footnote, color: \.secondaryLabel)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
