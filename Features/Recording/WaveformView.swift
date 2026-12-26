//
//  WaveformView.swift
//  SmartBrief
//

import SwiftUI

/// Bars that stay in place and grow with the voice.
struct WaveformView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var smoother = LevelSmoother()
    let loudness: SoundLevel
    let isPaused: Bool

    private static let barCount = 33

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isPaused)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let level = isPaused ? 0 : smoother.level(toward: loudness.current, at: time)
                let slot = size.width / CGFloat(Self.barCount)
                let width = min(slot * 0.55, 7)
                for index in 0..<Self.barCount {
                    let share = Self.share(of: index, at: reduceMotion ? 0 : time)
                    let height = max(width, size.height * level * share)
                    let bar = CGRect(
                        x: slot * (CGFloat(index) + 0.5) - width / 2,
                        y: (size.height - height) / 2,
                        width: width,
                        height: height
                    )
                    context.fill(Path(roundedRect: bar, cornerRadius: width / 2), with: .style(.tint))
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// How much of the full height a bar takes, from 0 to 1. Bars in the middle are taller,
    /// and each one swings at its own speed so they do not move as one block.
    private static func share(of index: Int, at time: TimeInterval) -> Double {
        let position = Double(index) / Double(barCount - 1) * 2 - 1
        let envelope = 1 - 0.7 * position * position
        let seed = Double(index) * 2.399
        let speed = 5 + 3 * sin(seed * 1.7)
        return envelope * (0.65 + 0.35 * sin(time * speed + seed))
    }
}

/// The microphone reports about ten times a second. This fills the frames between, rising faster than it falls.
private final class LevelSmoother {
    private var level = 0.0
    private var lastTime: TimeInterval?

    func level(toward target: Float, at time: TimeInterval) -> Double {
        let step = min(max(time - (lastTime ?? time), 0), 0.1)
        lastTime = time
        let speed = Double(target) > level ? 18.0 : 7.0
        level += (Double(target) - level) * (1 - exp(-step * speed))
        return level
    }
}
