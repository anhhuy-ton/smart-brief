//
//  AppRootView.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

struct AppRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var coordinator: AppCoordinator

    init(dependencies: AppDependencies) {
        _coordinator = StateObject(wrappedValue: AppCoordinator(dependencies: dependencies))
    }

    var body: some View {
        MSCoordinatorView(coordinator)
            .onChange(of: scenePhase) { _, phase in
                // Decided for v1: leaving the app cancels the import; the user can run it again.
                if phase == .background {
                    coordinator.importJob.cancel()
                }
            }
    }
}
