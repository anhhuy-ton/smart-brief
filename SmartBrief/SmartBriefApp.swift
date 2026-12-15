//
//  SmartBriefApp.swift
//  SmartBrief
//
//  Created by Huy Ton on 3/12/26.
//

import MoonStyle
import SwiftData
import SwiftUI

@main
struct SmartBriefApp: App {
    private let dependencies: AppDependencies

    init() {
        do {
            dependencies = try AppDependencies.live()
        } catch {
            fatalError("Could not open the SmartBrief database: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView(dependencies: dependencies)
                .msTheme(.standard)
        }
        .modelContainer(dependencies.container)
    }
}
