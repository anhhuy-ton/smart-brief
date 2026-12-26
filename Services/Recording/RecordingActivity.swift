//
//  RecordingActivity.swift
//  SmartBrief
//
//  Keeps the Lock Screen and Dynamic Island in step with the recording.
//

import ActivityKit
import Combine
import Foundation

@MainActor
final class RecordingActivity {
    typealias Content = RecordingActivityAttributes.ContentState

    /// Well under a minute, which is how long the Lock Screen clock runs without news.
    private static let refreshInterval: Duration = .seconds(20)

    private let recorder: RecordingController
    private var activity: Activity<RecordingActivityAttributes>?
    private var lastContent: Content?
    private var updates: Task<Void, Never>?
    private var refresher: Task<Void, Never>?
    private var cancellable: AnyCancellable?

    init(recorder: RecordingController) {
        self.recorder = recorder
        // Left over from a run that crashed or was closed.
        for old in Activity<RecordingActivityAttributes>.activities {
            Task { await old.end(nil, dismissalPolicy: .immediate) }
        }
        cancellable = recorder.$state
            .removeDuplicates()
            .sink { [weak self] state in self?.show(state) }
    }

    /// Nil when there is nothing to show.
    nonisolated static func content(for state: RecordingState, elapsed: TimeInterval, now: Date) -> Content? {
        let phase: RecordingActivityAttributes.Phase? = switch state {
        case .idle, .starting: nil
        case .recording: .recording
        case .interrupted: .paused
        case .saving: .saving
        case .failed(let failure): failure.hasAudio ? .stopped : nil
        }
        return phase.map { Content(phase: $0, elapsed: elapsed, updatedAt: now) }
    }

    private func show(_ state: RecordingState) {
        refresher?.cancel()
        guard let content = Self.content(for: state, elapsed: recorder.elapsed, now: .now) else {
            if state != .starting { end() }
            return
        }
        lastContent = content
        if let activity {
            update(activity, to: content)
        } else if content.phase == .recording {
            // Fails if the user turned Live Activities off. Recording does not need it.
            activity = try? Activity.request(attributes: RecordingActivityAttributes(), content: activityContent(content))
        }
        if content.phase == .recording { startRefreshing() }
    }

    private func end() {
        guard let activity else { return }
        self.activity = nil
        guard var content = lastContent, content.phase == .saving else {
            return enqueue { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        content.phase = .saved
        let final = ActivityContent(state: content, staleDate: nil)
        enqueue { await activity.end(final, dismissalPolicy: .after(.now + 15 * 60)) }
    }

    /// Removes the "saved" message once the user is back in the app.
    func clearFinished() {
        for old in Activity<RecordingActivityAttributes>.activities where old.id != activity?.id {
            enqueue { await old.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private func startRefreshing() {
        refresher = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.refreshInterval)
                guard !Task.isCancelled, let self, let activity,
                      let content = Self.content(for: recorder.state, elapsed: recorder.elapsed, now: .now)
                else { return }
                update(activity, to: content)
            }
        }
    }

    private func update(_ activity: Activity<RecordingActivityAttributes>, to content: Content) {
        let content = activityContent(content)
        enqueue { await activity.update(content) }
    }

    private func activityContent(_ content: Content) -> ActivityContent<Content> {
        let staleDate = content.phase == .recording ? content.clockEnd : nil
        return ActivityContent(state: content, staleDate: staleDate)
    }

    /// One at a time, so an older update never lands after a newer one.
    private func enqueue(_ work: @escaping () async -> Void) {
        updates = Task { [updates] in
            await updates?.value
            await work()
        }
    }
}
