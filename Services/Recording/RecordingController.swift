//
//  RecordingController.swift
//  SmartBrief
//
//  Runs one recording at a time: microphone → short files on disk → saved Brief.
//  The coordinator owns it, so recording goes on whatever screen is shown.
//

import Combine
import Foundation
import SwiftData

@MainActor
final class RecordingController: ObservableObject {
    @Published private(set) var state: RecordingState = .idle
    @Published private(set) var session: RecordingSession?
    /// Seconds safely written, so the time shown never promises more than what is saved.
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var isSpaceLow = false
    /// Recordings left behind when the app closed.
    @Published private(set) var unfinished: [UnfinishedRecording] = []

    /// How loud the microphone is, for the waveform.
    let loudness = SoundLevel()
    /// Hands audio to live text while it is shown. The saved recording never depends on it.
    let liveAudio = LiveAudio()

    private let store: RecordingStore
    private let capture: any AudioCapturing
    private let space: RecordingSpace
    private let audioDirectory: URL
    private let context: ModelContext

    private var writer: SegmentedAudioWriter?
    private var earlierDuration: TimeInterval = 0
    private var ticker: Task<Void, Never>?

    init(
        store: RecordingStore,
        capture: any AudioCapturing,
        space: RecordingSpace,
        audioDirectory: URL,
        context: ModelContext
    ) {
        self.store = store
        self.capture = capture
        self.space = space
        self.audioDirectory = audioDirectory
        self.context = context
    }

    /// Starts a new recording, or continues one the app left behind.
    /// Does nothing unless idle.
    func start(locale: Locale, continuing recording: UnfinishedRecording? = nil) async {
        guard state == .idle else { return }
        state = .starting
        let session = recording?.session ?? RecordingSession(locale: locale)
        earlierDuration = recording?.duration ?? 0
        elapsed = earlierDuration
        loudness.clear()

        guard await capture.requestPermission() else {
            state = .failed(.microphoneDenied)
            return
        }
        guard space.level != .full else {
            state = .failed(.notEnoughSpace)
            return
        }

        do {
            try store.save(session)
            let writer = SegmentedAudioWriter(
                directory: store.folder(for: session.id),
                firstPart: store.nextPartNumber(for: session.id),
                onFailure: { [weak self] _ in
                    Task { @MainActor [weak self] in self?.stopEarly(.writeFailed) }
                }
            )
            try capture.start(
                onBuffer: { [loudness, liveAudio] buffer in
                    writer.append(buffer)
                    loudness.append(buffer)
                    liveAudio.append(buffer)
                },
                onEvent: { [weak self] event in self?.handle(event) }
            )
            self.writer = writer
            self.session = session
            unfinished.removeAll { $0.id == session.id }
            state = .recording
            startTicker()
        } catch {
            if recording == nil { try? store.delete(session.id) }
            state = .failed(.microphoneUnavailable)
        }
    }

    func setLocale(_ locale: Locale) {
        guard var updated = session else { return }
        updated.localeIdentifier = locale.identifier
        session = updated
        try? store.save(updated)
    }

    /// Takes the microphone back after an interruption.
    func resume() {
        guard state == .interrupted else { return }
        try? capture.resume()
    }

    /// Stops and saves the recording as a Brief that is ready to transcribe.
    /// Returns nil if there was no audio or saving failed; after a failure the audio is still on disk.
    func finish() async -> Brief? {
        guard let session, state != .saving else { return nil }
        stopCapture()
        state = .saving
        do {
            let brief = try await saveBrief(session)
            reset()
            return brief
        } catch RecordingFailure.noAudio {
            try? store.delete(session.id)
            reset()
            return nil
        } catch {
            state = .failed(.saveFailed)
            return nil
        }
    }

    /// Saves a recording the app left behind.
    func save(_ recording: UnfinishedRecording) async -> Brief? {
        guard state == .idle else { return nil }
        session = recording.session
        elapsed = recording.duration
        let brief = await finish()
        if brief != nil { unfinished.removeAll { $0.id == recording.id } }
        return brief
    }

    /// Leaves a failed recording. Its audio stays on disk and shows up in `unfinished`.
    func closeFailure() async {
        guard case .failed = state else { return }
        reset()
        await loadUnfinished()
    }

    func discard(_ recording: UnfinishedRecording) {
        guard session?.id != recording.id else { return }
        try? store.delete(recording.id)
        unfinished.removeAll { $0.id == recording.id }
    }

    func loadUnfinished() async {
        let found = await store.unfinished(excluding: session?.id)
        // A recording may have started while the files were being read.
        unfinished = found.filter { $0.id != session?.id }
    }

    /// Updates the time shown, and stops before the storage is full.
    func refresh() {
        guard state == .recording, let writer else { return }
        elapsed = earlierDuration + writer.duration
        let level = space.level
        isSpaceLow = level != .enough
        if level == .full { stopEarly(.storageFull) }
    }

    private func handle(_ event: AudioCaptureEvent) {
        switch event {
        case .interrupted where state == .recording:
            refresh()
            guard state == .recording else { return }
            loudness.clear()
            state = .interrupted
        case .resumed where state == .interrupted:
            state = .recording
        default:
            break
        }
    }

    private func stopEarly(_ failure: RecordingFailure) {
        guard state == .recording || state == .interrupted else { return }
        stopCapture()
        // A failed write is almost always a full disk.
        state = .failed(space.level == .full ? .storageFull : failure)
    }

    private func stopCapture() {
        ticker?.cancel()
        ticker = nil
        capture.stop()
        writer?.close()
        if let writer { elapsed = earlierDuration + writer.duration }
        writer = nil
    }

    private func reset() {
        session = nil
        elapsed = 0
        earlierDuration = 0
        isSpaceLow = false
        state = .idle
    }

    private func startTicker() {
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                self?.refresh()
            }
        }
    }

    private func saveBrief(_ session: RecordingSession) async throws -> Brief {
        let id = session.id
        // The app may have closed after saving the Brief but before deleting the parts.
        if let saved = try context.fetch(FetchDescriptor<Brief>(predicate: #Predicate { $0.id == id })).first {
            try? store.delete(id)
            return saved
        }

        let audio = try await store.join(id, into: audioDirectory)
        let started = session.startedAt.formatted(date: .abbreviated, time: .shortened)
        let brief = Brief(
            title: String(localized: "Recording \(started)"),
            source: .recording,
            locale: session.locale,
            duration: audio.duration,
            createdAt: session.startedAt
        )
        brief.id = id
        brief.audioFileName = audio.fileName
        context.insert(brief)
        do {
            try context.save()
        } catch {
            context.delete(brief)
            throw error
        }
        // Only now is the audio safe in two places, so the parts can go.
        try? store.delete(id)
        return brief
    }
}
