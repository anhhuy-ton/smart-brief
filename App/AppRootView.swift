//
//  AppRootView.swift
//  SmartBrief
//

import MoonStyle
import SwiftUI

struct AppRootView: View {
    @StateObject private var coordinator = AppCoordinator()

    var body: some View {
        MSCoordinatorView(coordinator)
    }
}
