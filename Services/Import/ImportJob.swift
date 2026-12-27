//
//  ImportJob.swift
//  SmartBrief
//
//  Runs one import, retry or summary at a time and publishes its progress.
//  The coordinator owns it, so the work goes on while the user moves
//  between screens.
//

import Combine
import Foundation

@MainActor
final class ImportJob: ObservableObject {
    @Published private(set) var state: ImportState = .idle
    @Published private(set) var details: ImportDetails?
    @Published private(set) var isRunning = false
    /// The Brief being transcribed, once it exists. Nil before extraction ends and when idle.
    private(set) var runningBriefID: UUID?

    private let service: ImportService
    private let transcriber: any SpeechTranscribing
    private let summaries: SummaryService
    private var task: Task<Void, Never>?

    init(service: ImportService, transcriber: any SpeechTranscribing, summaries: SummaryService) {
        self.summaries = summaries
        self.service = service
        self.transcriber = transcriber
    }

    /// Returns nil, and does nothing, while another import is running.
    @discardableResult
    func start(_ request: ImportRequest) -> Task<Void, Never>? {
        guard task == nil else { return nil }
        details = ImportDetails(title: request.title, source: request.source, locale: request.locale)
        return run { [self] in
            defer {
                if request.deletesFileWhenDone {
                    try? FileManager.default.removeItem(at: request.url)
                }
            }
            var step = ImportStep.downloadModel
            var created: Brief?
            do {
                try await prepareModel(for: request.locale)
                step = .extractAudio
                state = .extracting
                let brief = try await service.importMedia(
                    at: request.url,
                    title: request.title,
                    source: request.source,
                    locale: request.locale,
                    onCreated: { brief in
                        created = brief
                        runningBriefID = brief.id
                        step = .transcribe
                        state = .transcribing(fraction: 0, duration: brief.duration)
                    },
                    onProgress: { fraction in
                        state = .transcribing(fraction: fraction, duration: created?.duration ?? 0)
                    }
                )
                await summarizeAndFinish(brief)
            } catch {
                state = .failed(created?.failure ?? ImportFailure(error), step: step, briefID: created?.id)
            }
        }
    }

    /// Transcribes a saved Brief's audio again. Returns nil while another import is running.
    @discardableResult
    func retry(_ brief: Brief) -> Task<Void, Never>? {
        guard task == nil else { return nil }
        details = ImportDetails(title: brief.title, source: brief.source, locale: brief.locale)
        runningBriefID = brief.id
        return run { [self] in
            var step = ImportStep.downloadModel
            do {
                try await prepareModel(for: brief.locale)
                step = .transcribe
                state = .transcribing(fraction: 0, duration: brief.duration)
                try await service.retry(brief) { fraction in
                    state = .transcribing(fraction: fraction, duration: brief.duration)
                }
                await summarizeAndFinish(brief)
            } catch {
                state = .failed(brief.failure ?? ImportFailure(error), step: step, briefID: brief.id)
            }
        }
    }

    /// Makes only the summary again. Returns nil while other work is running.
    @discardableResult
    func summarize(_ brief: Brief) -> Task<Void, Never>? {
        guard task == nil else { return nil }
        details = ImportDetails(title: brief.title, source: brief.source, locale: brief.locale)
        runningBriefID = brief.id
        return run { [self] in await summarizeAndFinish(brief) }
    }

    func cancel() {
        task?.cancel()
    }

    /// Cancels the running import and returns once it has stopped and saved.
    func cancelAndWait() async {
        guard let task else { return }
        task.cancel()
        await task.value
    }

    /// Clears a finished or failed import. Does nothing while one is running.
    func reset() {
        guard task == nil else { return }
        state = .idle
        details = nil
    }

    /// The transcript is saved by now, so the job finishes even if the summary does not; the Brief says why.
    private func summarizeAndFinish(_ brief: Brief) async {
        state = .summarizing(fraction: 0)
        await summaries.summarize(brief) { [weak self] in self?.state = .summarizing(fraction: $0) }
        state = .finished(briefID: brief.id)
    }

    private func run(_ work: @escaping () async -> Void) -> Task<Void, Never> {
        let task = Task { [weak self] in
            await work()
            self?.task = nil
            self?.runningBriefID = nil
            self?.isRunning = false
        }
        self.task = task
        isRunning = true
        return task
    }

    private func prepareModel(for locale: Locale) async throws {
        switch await transcriber.availability(for: locale) {
        case .available:
            return
        case .needsDownload:
            state = .downloadingModel(0)
            for try await fraction in transcriber.prepareAsset(for: locale) {
                state = .downloadingModel(fraction)
            }
            try Task.checkCancellation()
        case .unavailable(let reason):
            throw AIError.unavailable(reason: reason)
        }
    }
}
