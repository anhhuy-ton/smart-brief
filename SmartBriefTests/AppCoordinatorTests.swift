//
//  AppCoordinatorTests.swift
//  SmartBriefTests
//

import Foundation
import Testing
@testable import SmartBrief

@MainActor
struct AppCoordinatorTests {
    @Test func startsOnLibraryWithNothingPresented() {
        let coordinator = AppCoordinator()
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.presentation == nil)
    }

    @Test func showBriefPushesItsTranscript() {
        let coordinator = AppCoordinator()
        let id = UUID()
        coordinator.showBrief(id)
        #expect(coordinator.path == [.transcript(id)])
    }

    @Test func showBriefFromTranscriptStacksOnTop() {
        let coordinator = AppCoordinator()
        let first = UUID()
        let second = UUID()
        coordinator.showBrief(first)
        coordinator.showBrief(second)
        #expect(coordinator.path == [.transcript(first), .transcript(second)])
    }
}
