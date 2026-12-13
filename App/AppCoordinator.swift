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
import SwiftUI

@MainActor
final class AppCoordinator: MSCoordinator {
    @Published var path: [AppRoute] = []
    @Published var presentation: MSPresentation<AppRoute>?

    func rootView() -> some View {
        LibraryView { [weak self] id in
            self?.showBrief(id)
        }
    }

    func destination(for route: AppRoute) -> some View {
        switch route {
        case .transcript(let id):
            TranscriptView(briefID: id)
        }
    }

    func showBrief(_ id: UUID) {
        push(.transcript(id))
    }
}
