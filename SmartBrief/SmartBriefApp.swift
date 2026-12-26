//
//  SmartBriefApp.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import AtlasDesign
import SwiftData
import SwiftUI

@main
struct SmartBriefApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let dependencies: AppDependencies
    private let coordinator: AppCoordinator
    private let settings: SettingsCoordinator

    init() {
        do {
            dependencies = try AppDependencies.live()
        } catch {
            fatalError("Could not open the SmartBrief database: \(error)")
        }
        coordinator = AppCoordinator(dependencies: dependencies)
        settings = SettingsCoordinator(dependencies: dependencies, importJob: coordinator.importJob)
    }

    var body: some Scene {
        WindowGroup {
            AppRootView(coordinator: coordinator, settings: settings)
                .adTheme(.smartBrief)
                .roundedFont()
        }
        .modelContainer(dependencies.container)
    }
}
