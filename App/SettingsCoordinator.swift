//
//  SettingsCoordinator.swift
//  SmartBrief
//
//  Navigation inside the Settings tab.
//

import Combine
import AtlasDesign
import SwiftUI

enum SettingsRoute: Hashable {
    case storage
    case audioFiles
    case speechModels
    case licenses
    case license(SoftwareLicense)
}

@MainActor
final class SettingsCoordinator: ADCoordinator {
    @Published var path: [SettingsRoute] = []
    @Published var presentation: ADPresentation<SettingsRoute>?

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
        SettingsView(
            storage: storage,
            onShowStorage: { [weak self] in self?.push(.storage) },
            onShowLicenses: { [weak self] in self?.push(.licenses) }
        )
    }

    @ViewBuilder
    func destination(for route: SettingsRoute) -> some View {
        switch route {
        case .storage:
            StorageView(
                model: storage,
                onShowAudio: { [weak self] in self?.push(.audioFiles) },
                onShowModels: { [weak self] in self?.push(.speechModels) }
            )
        case .audioFiles:
            AudioFilesView(model: storage)
        case .speechModels:
            SpeechModelsView(model: storage)
        case .licenses:
            LicensesView { [weak self] in self?.push(.license($0)) }
        case .license(let license):
            LicenseTextView(license: license)
        }
    }
}
