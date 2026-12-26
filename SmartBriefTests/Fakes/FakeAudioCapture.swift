//
//  FakeAudioCapture.swift
//  SmartBriefTests
//
//  A microphone the test plays: it pushes tones and interruptions by hand.
//

import AVFoundation
import Foundation
@testable import SmartBrief

@MainActor
final class FakeAudioCapture: AudioCapturing {
    var isPermitted = true
    var startError: (any Error)?
    var resumeError: (any Error)?
    private(set) var isRunning = false
    private var onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?
    private var onEvent: ((AudioCaptureEvent) -> Void)?

    func requestPermission() async -> Bool { isPermitted }

    func start(
        onBuffer: @escaping @Sendable (AVAudioPCMBuffer) -> Void,
        onEvent: @escaping (AudioCaptureEvent) -> Void
    ) throws {
        if let startError { throw startError }
        self.onBuffer = onBuffer
        self.onEvent = onEvent
        isRunning = true
    }

    func resume() throws {
        if let resumeError { throw resumeError }
        onEvent?(.resumed)
    }

    func stop() {
        isRunning = false
        onBuffer = nil
        onEvent = nil
    }

    func send(_ event: AudioCaptureEvent) { onEvent?(event) }

    func speak(seconds: Int) {
        for _ in 0..<seconds { onBuffer?(ToneBuffer.make(seconds: 1)) }
    }
}

nonisolated enum ToneBuffer {
    static func make(seconds: Double, sampleRate: Double = 48_000, channels: AVAudioChannelCount = 1) -> AVAudioPCMBuffer {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: channels)!
        let frames = AVAudioFrameCount(seconds * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        for channel in 0..<Int(channels) {
            for frame in 0..<Int(frames) {
                buffer.floatChannelData![channel][frame] = Float(sin(2 * .pi * 440 * Double(frame) / sampleRate)) * 0.5
            }
        }
        return buffer
    }
}
