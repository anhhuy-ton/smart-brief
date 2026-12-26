//
//  MicrophoneCapture.swift
//  SmartBrief
//
//  Reads the microphone with AVAudioEngine and brings it back after
//  calls, headset changes and audio system restarts.
//

import AVFoundation
import Foundation

final class MicrophoneCapture: AudioCapturing {
    private var engine = AVAudioEngine()
    private var onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?
    private var onEvent: ((AudioCaptureEvent) -> Void)?
    private var observers: [Task<Void, Never>] = []

    func requestPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start(
        onBuffer: @escaping @Sendable (AVAudioPCMBuffer) -> Void,
        onEvent: @escaping (AudioCaptureEvent) -> Void
    ) throws {
        self.onBuffer = onBuffer
        self.onEvent = onEvent
        do {
            let session = AVAudioSession.sharedInstance()
            // No Bluetooth option: a headset in a bag would replace the iPhone's better microphone.
            try session.setCategory(.record, mode: .default)
            // An incoming call only interrupts the lecture if the user answers it.
            try? session.setPrefersNoInterruptionsFromSystemAlerts(true)
            // iOS mutes haptics while recording unless asked not to.
            try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try startEngine()
        } catch {
            stop()
            throw error
        }
        observe()
    }

    func resume() throws {
        try startEngine()
        onEvent?(.resumed)
    }

    func stop() {
        observers.forEach { $0.cancel() }
        observers = []
        onBuffer = nil
        onEvent = nil
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startEngine() throws {
        guard let onBuffer else { throw RecordingFailure.microphoneUnavailable }
        try AVAudioSession.sharedInstance().setActive(true)

        // The input format can change between starts, so the tap is installed again each time.
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        let format = input.outputFormat(forBus: 0)
        // installTap raises an exception, not an error, for an empty format.
        guard format.sampleRate > 0, format.channelCount > 0 else { throw RecordingFailure.microphoneUnavailable }
        Self.installTap(on: input, format: format, onBuffer: onBuffer)
        engine.prepare()
        try engine.start()
    }

    /// Nonisolated, so the tap block does not inherit the main actor: AVFoundation calls it on an audio thread.
    private nonisolated static func installTap(
        on input: AVAudioInputNode,
        format: AVAudioFormat,
        onBuffer: @escaping @Sendable (AVAudioPCMBuffer) -> Void
    ) {
        input.installTap(onBus: 0, bufferSize: 4_096, format: format) { buffer, _ in onBuffer(buffer) }
    }

    private func observe() {
        let center = NotificationCenter.default
        observers = [
            Task { [weak self] in
                for await notification in center.notifications(named: AVAudioSession.interruptionNotification) {
                    let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                    switch raw.flatMap(AVAudioSession.InterruptionType.init) {
                    case .began: self?.onEvent?(.interrupted)
                    // Tried even without `shouldResume`: the user asked to record and has not pressed stop.
                    case .ended: self?.recover()
                    default: break
                    }
                }
            },
            Task { [weak self] in
                for await notification in center.notifications(named: .AVAudioEngineConfigurationChange) {
                    guard let self, notification.object as? AVAudioEngine === engine else { continue }
                    recover()
                }
            },
            Task { [weak self] in
                for await _ in center.notifications(named: AVAudioSession.mediaServicesWereResetNotification) {
                    guard let self else { return }
                    // The old engine is dead after a reset.
                    engine = AVAudioEngine()
                    try? AVAudioSession.sharedInstance().setCategory(.record, mode: .default)
                    recover()
                }
            },
        ]
    }

    private func recover() {
        do {
            try resume()
        } catch {
            onEvent?(.interrupted)
        }
    }
}
