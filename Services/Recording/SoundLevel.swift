//
//  SoundLevel.swift
//  SmartBrief
//

import AVFoundation
import Foundation

/// How loud the microphone is right now.
/// Written from the audio thread and read by the waveform, so a lock guards it.
nonisolated final class SoundLevel: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Float = 0

    /// From 0 (quiet room) to 1 (loud voice).
    var current: Float {
        lock.withLock { value }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        let level = Loudness.level(Loudness.decibels(UnsafeBufferPointer(start: samples, count: Int(buffer.frameLength))))
        lock.withLock { value = level }
    }

    func clear() {
        lock.withLock { value = 0 }
    }
}

nonisolated enum Loudness {
    /// A quiet room measures about -48 dB on a Mac microphone, a close voice about -18 dB.
    private static let quiet: Float = -50
    private static let loud: Float = -12

    static func decibels(_ samples: some Collection<Float>) -> Float {
        guard !samples.isEmpty else { return -120 }
        let power = samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(samples.count)
        return 10 * log10(max(power, 1e-12))
    }

    static func level(_ decibels: Float) -> Float {
        min(max((decibels - quiet) / (loud - quiet), 0), 1)
    }
}
