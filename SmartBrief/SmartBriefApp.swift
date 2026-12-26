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
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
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
                .msTheme(.smartBrief)
                .roundedFont()
        }
        .modelContainer(dependencies.container)
    }
}
