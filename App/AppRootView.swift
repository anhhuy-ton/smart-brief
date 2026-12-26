//
//  AppRootView.swift
//  SmartBrief
//

import AtlasDesign
import SwiftUI

struct AppRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    // Owned by the app: views may be rebuilt, navigation and running work must not be.
    let coordinator: AppCoordinator
    let settings: SettingsCoordinator

    var body: some View {
        TabView {
            Tab("Library", systemImage: "waveform") {
                ADCoordinatorView(coordinator)
            }
            Tab("Settings", systemImage: "gearshape") {
                ADCoordinatorView(settings)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: coordinator.didEnterBackground()
            case .active: coordinator.didBecomeActive()
            default: break
            }
        }
    }
}
