//
//  AudioCapturing.swift
//  SmartBrief
//

import AVFoundation
import Foundation

enum AudioCaptureEvent {
    /// A call, Siri or another app took the microphone.
    case interrupted
    /// The microphone works again and audio is flowing.
    case resumed
}

/// The microphone, behind a protocol so recording can be tested without one.
@MainActor
protocol AudioCapturing: AnyObject {
    func requestPermission() async -> Bool

    /// `onBuffer` runs on an audio thread. `onEvent` runs on the main actor.
    func start(
        onBuffer: @escaping @Sendable (AVAudioPCMBuffer) -> Void,
        onEvent: @escaping (AudioCaptureEvent) -> Void
    ) throws

    /// Tries to take the microphone back after an interruption.
    func resume() throws

    func stop()
}
