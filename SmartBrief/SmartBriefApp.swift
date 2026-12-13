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
    var body: some Scene {
        WindowGroup {
            AppRootView()
                .msTheme(.standard)
        }
        .modelContainer(for: [Brief.self, BriefSegment.self])
    }
}
