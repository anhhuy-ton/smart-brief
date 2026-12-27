//
//  QuizResultView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct QuizResultView: View {
    @Environment(\.adTheme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize = 160
    let attempt: QuizAttempt
    /// Tries before this one, oldest first.
    let earlier: [QuizAttempt]
    let onAgain: () -> Void
    let onNewQuestions: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: theme.spacing.large) {
                ADProgressRing(value: attempt.correct, total: attempt.total, tint: attempt.correct == attempt.total ? \.success : \.tint) {
                    ADText(verbatim: attempt.score, style: .largeTitle, weight: .bold)
                        .monospacedDigit()
                }
                .frame(width: ringSize, height: ringSize)
                ADText(attempt.correct == attempt.total ? "All correct" : "\(attempt.correct) of \(attempt.total) correct", style: .title2, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: theme.spacing.small) {
                    ADButton("Try again", isFullWidth: true, action: onAgain)
                    ADButton("New questions", systemImage: "sparkles", variant: .bordered, isFullWidth: true, action: onNewQuestions)
                    ADButton("Done", variant: .plain, isFullWidth: true, action: onClose)
                }
                .controlSize(.large)
                if !earlier.isEmpty { history }
            }
            .padding()
            .padding(.top, theme.spacing.large)
        }
    }

    private var history: some View {
        ADCard {
            VStack(alignment: .leading, spacing: theme.spacing.small) {
                ADText("Earlier tries", style: .headline)
                ForEach(Array(earlier.suffix(5).reversed().enumerated()), id: \.offset) { _, attempt in
                    HStack {
                        ADText(verbatim: attempt.finishedAt.formatted(date: .abbreviated, time: .shortened), style: .subheadline, color: \.secondaryLabel)
                        Spacer()
                        ADText(verbatim: attempt.score, style: .subheadline, weight: .semibold)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
