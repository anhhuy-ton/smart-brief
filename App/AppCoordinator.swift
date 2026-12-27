//
//  AppCoordinator.swift
//  SmartBrief
//
//  Owns navigation for the whole app. Screens report intents through
//  closures; only this type changes the stack or presents modals.
//

import Combine
import Foundation
import AtlasDesign
import SwiftData
import SwiftUI

@MainActor
final class AppCoordinator: ADCoordinator {
    @Published var path: [AppRoute] = []
    @Published var presentation: ADPresentation<AppRoute>?

    let importJob: ImportJob
    let recorder: RecordingController
    let player: AudioPlayer
    let liveTranscript: LiveTranscript
    private let recordingActivity: RecordingActivity
    /// iOS may not run speech recognition while the phone is locked, so a recording stopped there waits for the app to open.
    private var briefToTranscribe: UUID?
    private var isInBackground = false
    private let dependencies: AppDependencies
    private var cancellables = Set<AnyCancellable>()

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        recorder = dependencies.recorder
        player = AudioPlayer(audioDirectory: dependencies.importService.extractor.audioDirectory)
        liveTranscript = LiveTranscript(audio: dependencies.recorder.liveAudio, transcriber: dependencies.transcriber)
        recordingActivity = RecordingActivity(recorder: dependencies.recorder)
        importJob = ImportJob(
            service: dependencies.importService,
            transcriber: dependencies.transcriber,
            summaries: dependencies.summaries
        )
        importJob.$state
            .sink { [weak self] state in
                guard case .finished(let briefID) = state else { return }
                self?.replaceProcessing(with: .summary(briefID))
            }
            .store(in: &cancellables)
        StopRecordingIntent.stop = { [weak self] in await self?.stopRecording().value }
    }

    func didEnterBackground() {
        isInBackground = true
        // Decided for v1: leaving the app cancels the import; the user can run it again.
        importJob.cancel()
    }

    @discardableResult
    func didBecomeActive() -> Task<Void, Never>? {
        isInBackground = false
        recordingActivity.clearFinished()
        guard let id = briefToTranscribe, recorder.state == .idle else { return nil }
        briefToTranscribe = nil
        return Task { if let brief = brief(withID: id) { await transcribe(brief) } }
    }

    func rootView() -> some View {
        LibraryView(
            importJob: importJob,
            recorder: recorder,
            onSelect: { [weak self] id in self?.showBrief(id) },
            onImport: { [weak self] in self?.showImport() },
            onRecord: { [weak self] in self?.startRecording() },
            onSaveRecording: { [weak self] in self?.saveRecording($0) },
            onContinueRecording: { [weak self] in self?.startRecording(continuing: $0) },
            onDelete: { [weak self] id in self?.deleteBrief(id) }
        )
    }

    @ViewBuilder
    func destination(for route: AppRoute) -> some View {
        switch route {
        case .summary(let id):
            SummaryView(
                briefID: id,
                importJob: importJob,
                onSummarize: { [weak self] in self?.summarize(id) },
                onShowTranscript: { [weak self] start in self?.push(.transcript(id, start: start)) },
                onQuiz: { [weak self] in self?.push(.quiz(id)) }
            )
            .toolbarVisibility(.hidden, for: .tabBar)
        case .transcript(let id, let start):
            TranscriptView(
                briefID: id,
                start: start,
                player: player,
                importJob: importJob,
                onRetry: { [weak self] in self?.retry(id) }
            )
            .toolbarVisibility(.hidden, for: .tabBar)
        case .quiz(let id):
            if let brief = brief(withID: id) {
                QuizView(
                    model: QuizViewModel(brief: brief, service: self.dependencies.quizzes),
                    player: player,
                    onClose: { [weak self] in self?.path.removeAll { $0 == .quiz(id) } }
                )
                .toolbarVisibility(.hidden, for: .tabBar)
            }
        case .importMedia:
            ImportSourceView(
                onStart: { [weak self] request in self?.startImport(request) },
                onCancel: { [weak self] in self?.dismiss() }
            )
        case .processing:
            ProcessingView(
                job: importJob,
                onCancel: { [weak self] in self?.importJob.cancel() },
                onRetry: { [weak self] briefID in self?.retry(briefID) },
                onClose: { [weak self] in self?.closeImport() }
            )
            .toolbarVisibility(.hidden, for: .tabBar)
        case .recording:
            RecordingView(
                recorder: recorder,
                liveTranscript: liveTranscript,
                onStop: { [weak self] in self?.stopRecording() },
                onClose: { [weak self] in self?.closeRecording() }
            )
        }
    }

    /// A Brief opens on its summary. One that failed has only its transcript screen, which explains and retries.
    func showBrief(_ id: UUID) {
        push(brief(withID: id)?.status == .ready ? .summary(id) : .transcript(id))
    }

    func summarize(_ briefID: UUID) {
        guard let brief = brief(withID: briefID) else { return }
        importJob.reset()
        importJob.summarize(brief)
    }

    func showImport() {
        guard !importJob.isRunning else { return }
        present(.sheet(.importMedia))
    }

    func startImport(_ request: ImportRequest) {
        dismiss()
        importJob.reset()
        guard importJob.start(request) != nil else { return }
        push(.processing)
    }

    /// A lecture does not wait: recording starts at once and stops any import, which can be tried again later.
    @discardableResult
    func startRecording(continuing recording: UnfinishedRecording? = nil) -> Task<Void, Never> {
        importJob.cancel()
        player.stop()
        present(.fullScreenCover(.recording))
        return Task { await recorder.start(locale: SpeechLanguage.lastRecorded.locale, continuing: recording) }
    }

    /// Saves the recording, then transcribes it. If saving fails, the recording screen stays and explains.
    @discardableResult
    func stopRecording() -> Task<Void, Never> {
        Task {
            let brief = await recorder.finish()
            if recorder.state == .idle { dismiss() }
            if let brief { await transcribe(brief) }
        }
    }

    @discardableResult
    func saveRecording(_ recording: UnfinishedRecording) -> Task<Void, Never> {
        Task {
            if let brief = await recorder.save(recording) {
                await transcribe(brief)
            } else if case .failed = recorder.state {
                present(.fullScreenCover(.recording))
            }
        }
    }

    @discardableResult
    func closeRecording() -> Task<Void, Never> {
        dismiss()
        return Task { await recorder.closeFailure() }
    }

    private func transcribe(_ brief: Brief) async {
        guard !isInBackground else {
            briefToTranscribe = brief.id
            return
        }
        guard brief.status != .ready else { return showBrief(brief.id) }
        await importJob.cancelAndWait()
        retry(brief.id)
    }

    /// Runs transcription again for a failed Brief, from its Transcript or from Processing.
    func retry(_ briefID: UUID) {
        guard let brief = brief(withID: briefID) else { return }
        importJob.reset()
        guard importJob.retry(brief) != nil else { return }
        if path.last == .processing {
            return
        }
        if path.last == .transcript(briefID) {
            path.removeLast()
        }
        push(.processing)
    }

    func closeImport() {
        importJob.reset()
        path.removeAll { $0 == .processing }
    }

    /// If the Brief is still being transcribed, stops that import first,
    /// so nothing writes to the Brief or reads its audio after it is gone.
    @discardableResult
    func deleteBrief(_ id: UUID) -> Task<Void, Never>? {
        guard importJob.runningBriefID == id else {
            performDelete(id)
            return nil
        }
        return Task { [weak self] in
            guard let self else { return }
            await importJob.cancelAndWait()
            importJob.reset()
            path.removeAll { $0 == .processing }
            performDelete(id)
        }
    }

    private func performDelete(_ id: UUID) {
        guard let brief = brief(withID: id) else { return }
        try? dependencies.importService.delete(brief)
        path.removeAll { route in
            switch route {
            case .summary(id), .transcript(id, _), .quiz(id): true
            default: false
            }
        }
    }

    private func replaceProcessing(with route: AppRoute) {
        guard let index = path.lastIndex(of: .processing) else { return }
        path[index] = route
    }

    private func brief(withID id: UUID) -> Brief? {
        let descriptor = FetchDescriptor<Brief>(predicate: #Predicate { $0.id == id })
        return try? dependencies.container.mainContext.fetch(descriptor).first
    }
}
