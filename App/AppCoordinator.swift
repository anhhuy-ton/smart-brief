//
//  AppCoordinator.swift
//  SmartBrief
//
//  Owns navigation for the whole app. Screens report intents through
//  closures; only this type changes the stack or presents modals.
//

import Combine
import Foundation
import MoonStyle
import SwiftData
import SwiftUI

@MainActor
final class AppCoordinator: MSCoordinator {
    @Published var path: [AppRoute] = []
    @Published var presentation: MSPresentation<AppRoute>?

    let importJob: ImportJob
    private let dependencies: AppDependencies
    private var cancellables = Set<AnyCancellable>()

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        importJob = ImportJob(service: dependencies.importService, transcriber: dependencies.transcriber)
        importJob.$state
            .sink { [weak self] state in
                guard case .finished(let briefID) = state else { return }
                self?.replaceProcessing(with: .transcript(briefID))
            }
            .store(in: &cancellables)
    }

    func rootView() -> some View {
        LibraryView(
            importJob: importJob,
            onSelect: { [weak self] id in self?.showBrief(id) },
            onImport: { [weak self] in self?.showImport() },
            onDelete: { [weak self] id in self?.deleteBrief(id) }
        )
    }

    @ViewBuilder
    func destination(for route: AppRoute) -> some View {
        switch route {
        case .transcript(let id):
            TranscriptView(
                briefID: id,
                importJob: importJob,
                onRetry: { [weak self] in self?.retry(id) }
            )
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
        }
    }

    func showBrief(_ id: UUID) {
        push(.transcript(id))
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
        path.removeAll { $0 == .transcript(id) }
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
