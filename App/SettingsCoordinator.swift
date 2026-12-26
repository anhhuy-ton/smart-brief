//
//  SettingsCoordinator.swift
//  SmartBrief
//
//  Navigation inside the Settings tab.
//

import Combine
import MoonStyle
import SwiftUI

enum SettingsRoute: Hashable {
    case storage
    case audioFiles
}

@MainActor
final class SettingsCoordinator: MSCoordinator {
    @Published var path: [SettingsRoute] = []
    @Published var presentation: MSPresentation<SettingsRoute>?

    private let storage: StorageViewModel

    init(dependencies: AppDependencies, importJob: ImportJob) {
        storage = StorageViewModel(
            storage: dependencies.storage,
            importService: dependencies.importService,
            transcriber: dependencies.transcriber,
            space: dependencies.space,
            recorder: dependencies.recorder,
            importJob: importJob
        )
    }

    func rootView() -> some View {
        SettingsView(storage: storage) { [weak self] in self?.push(.storage) }
    }

    @ViewBuilder
    func destination(for route: SettingsRoute) -> some View {
        switch route {
        case .storage:
            StorageView(model: storage) { [weak self] in self?.push(.audioFiles) }
        case .audioFiles:
            AudioFilesView(model: storage)
        }
    }
}
