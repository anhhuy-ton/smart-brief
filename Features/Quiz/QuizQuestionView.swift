//
//  QuizQuestionView.swift
//  SmartBrief
//
//  One question. After an answer it shows what was right, why, and lets the
//  student hear that part of the lecture.
//

import AtlasDesign
import SwiftUI

struct QuizQuestionView: View {
    @Environment(\.adTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let question: QuizQuestion
    let number: Int
    let total: Int
    let picked: Int?
    let isLast: Bool
    @ObservedObject var player: AudioPlayer
    let onPick: (Int) -> Void
    let onNext: () -> Void

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: theme.spacing.large) {
                    VStack(alignment: .leading, spacing: theme.spacing.small) {
                        ADProgressBar(value: number, total: total)
                            .accessibilityHidden(true)
                        ADText("Question \(number) of \(total)", style: .subheadline, color: \.secondaryLabel)
                        ADText(verbatim: question.prompt, style: .title2, weight: .bold)
                            .accessibilityAddTraits(.isHeader)
                    }
                    VStack(spacing: theme.spacing.small) {
                        ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                            ADChoiceRow(key: Self.letters[index], text: option, state: state(of: index), stateLabel: label(of: index)) {
                                withAnimation(theme.motion.animation(\.standard, reduceMotion: reduceMotion)) { onPick(index) }
                            }
                            .allowsHitTesting(picked == nil)
                        }
                    }
                    if picked != nil {
                        explanation.id(Self.explanationID)
                    }
                }
                .padding()
            }
            .onChange(of: picked) {
                guard picked != nil else { return }
                AccessibilityNotification.Announcement(isCorrect ? String(localized: "Correct") : String(localized: "Not quite")).post()
                withAnimation(theme.motion.animation(\.standard, reduceMotion: reduceMotion)) {
                    scroll.scrollTo(Self.explanationID, anchor: .bottom)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if picked != nil {
                ADButton(isLast ? "See your score" : "Next question", isFullWidth: true, action: onNext)
                    .controlSize(.large)
                    .padding()
                    .background(.bar)
            }
        }
        .sensoryFeedback(trigger: picked) { _, picked in
            picked == nil ? nil : (isCorrect ? .success : .error)
        }
    }

    private static let letters = ["A", "B", "C", "D"]
    private static let explanationID = "explanation"

    private var isCorrect: Bool {
        picked == question.correctOptionIndex
    }

    private var explanation: some View {
        ADCard {
            VStack(alignment: .leading, spacing: theme.spacing.small) {
                ADText(isCorrect ? "Correct" : "Not quite", style: .headline, color: isCorrect ? \.success : \.destructive)
                ADText(verbatim: question.explanation)
                if player.availability == .ready {
                    ADButton(
                        player.isPlaying ? "Pause" : "Hear it at \(RecordingTime.text(question.start))",
                        systemImage: player.isPlaying ? "pause.fill" : "play.fill",
                        variant: .bordered
                    ) {
                        player.isPlaying ? player.pause() : player.play(from: question.start)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func state(of index: Int) -> ADChoiceState {
        guard let picked else { return .idle }
        if index == question.correctOptionIndex { return .correct }
        return index == picked ? .incorrect : .dimmed
    }

    private func label(of index: Int) -> Text? {
        switch state(of: index) {
        case .correct: Text("Correct answer")
        case .incorrect: Text("Your answer, wrong")
        default: nil
        }
    }
}
