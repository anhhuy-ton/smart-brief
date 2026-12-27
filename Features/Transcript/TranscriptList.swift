//
//  TranscriptList.swift
//  SmartBrief
//
//  The lines of a transcript. The line being heard is marked and kept in view.
//

import AtlasDesign
import SwiftData
import SwiftUI

struct TranscriptList: View {
    @Environment(\.adColors) private var colors
    private let segments: [BriefSegment]
    private let starts: [TimeInterval]
    /// Not observed: only a change of line redraws the list, not every tick of the clock.
    private let player: AudioPlayer
    @State private var current: Int?
    /// Off once the reader scrolls away, back on when they tap a line.
    @State private var isFollowing = true
    @State private var isPlayable = false

    init(segments: [BriefSegment], start: TimeInterval?, player: AudioPlayer) {
        self.segments = segments
        self.player = player
        starts = segments.map(\.start)
        _current = State(initialValue: start.flatMap { Self.line(at: $0, in: segments.map(\.start)) })
    }

    var body: some View {
        ScrollViewReader { proxy in
            List(segments.indices, id: \.self) { index in
                Button {
                    isFollowing = true
                    player.play(from: starts[index])
                } label: {
                    TranscriptSegmentRow(segment: segments[index])
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .allowsHitTesting(isPlayable)
                .accessibilityHint(isPlayable ? "Plays the audio from here" : "")
                .listRowBackground(index == current ? colors.tintFill : Color.clear)
            }
            .listStyle(.plain)
            .onAppear {
                if let current { proxy.scrollTo(current, anchor: .top) }
            }
            .onScrollPhaseChange { _, phase in
                if phase == .interacting { isFollowing = false }
            }
            .onReceive(player.$availability) { isPlayable = $0 == .ready }
            .onReceive(player.$currentTime) { time in
                guard player.isPlaying || time > 0 else { return }
                let line = Self.line(at: time, in: starts)
                guard line != current else { return }
                current = line
                guard isFollowing, player.isPlaying, let line else { return }
                withAnimation { proxy.scrollTo(line, anchor: .center) }
            }
        }
    }

    static func line(at time: TimeInterval, in starts: [TimeInterval]) -> Int? {
        starts.lastIndex { $0 <= time }
    }
}
