//
//  QuizView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct QuizView: View {
    @Environment(\.adTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model: QuizViewModel
    private let player: AudioPlayer
    let onClose: () -> Void

    init(model: @autoclosure @escaping () -> QuizViewModel, player: AudioPlayer, onClose: @escaping () -> Void) {
        _model = StateObject(wrappedValue: model())
        self.player = player
        self.onClose = onClose
    }

    var body: some View {
        Group {
            switch model.step {
            case .writing(let fraction): writing(fraction)
            case .question(let index): question(index)
            case .result(let attempt):
                QuizResultView(
                    attempt: attempt,
                    earlier: Array((model.brief.quiz?.attempts ?? []).dropLast()),
                    onAgain: model.restart,
                    onNewQuestions: { model.writeQuestions() },
                    onClose: onClose
                )
            case .failed(let failure): failed(failure)
            }
        }
        .adBackground(\.groupedBackground)
        .navigationTitle("Quiz")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            player.load(model.brief.audioFileName, title: model.brief.title)
            model.start()
        }
        .onDisappear {
            model.cancel()
            player.stop()
        }
        .onChange(of: scenePhase) { _, phase in
            // Like summaries: iOS limits AI work in the background.
            if phase == .background { model.cancel() }
        }
    }

    @ViewBuilder
    private func question(_ index: Int) -> some View {
        if let question = model.question {
            QuizQuestionView(
                question: question,
                number: index + 1,
                total: model.questions.count,
                picked: model.pickedOption,
                isLast: model.isLastQuestion,
                player: player,
                onPick: model.pick,
                onNext: {
                    player.pause()
                    model.next()
                }
            )
            .id(index)
        }
    }

    private func writing(_ fraction: Double) -> some View {
        VStack(spacing: theme.spacing.medium) {
            ADIcon(systemName: "sparkles", textStyle: .largeTitle, color: \.tint)
            ADText("Writing your questions", style: .title3, weight: .semibold)
            ADProgressBar(value: Int((fraction * 100).rounded()), total: 100)
            ADText("Keep SmartBrief open until this is done.", style: .footnote, color: \.secondaryLabel)
            ADButton("Stop", variant: .bordered, action: model.cancel)
        }
        .padding(theme.spacing.extraLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func failed(_ failure: QuizFailure) -> some View {
        ADEmptyState(
            systemImage: "sparkles",
            title: "No new questions",
            message: "\(failure.message)",
            action: failure.canRetry ? ADButtonAction("Try again") { model.writeQuestions() } : nil,
            secondaryAction: model.brief.quiz == nil ? nil : ADButtonAction("Use the old questions", variant: .plain, handler: model.restart)
        )
    }
}
