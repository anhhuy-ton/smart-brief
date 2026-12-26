//
//  LiveAudio.swift
//  SmartBrief
//

import AVFoundation
import Foundation

/// Passes microphone audio to the window that live text reads, if there is one.
/// Without a window it does no work, so a locked phone spends nothing on it.
nonisolated final class LiveAudio: @unchecked Sendable {
    private let lock = NSLock()
    private var window: SpeechWindow?

    func attach(_ window: SpeechWindow) {
        lock.withLock { self.window = window }
    }

    /// Does nothing if another window has taken over.
    func detach(_ window: SpeechWindow) {
        lock.withLock { if self.window === window { self.window = nil } }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.withLock { window }?.append(buffer)
    }
}

/// The last seconds of speech as 16 kHz mono samples, which is what speech models read.
nonisolated final class SpeechWindow: @unchecked Sendable {
    static let sampleRate = 16_000
    /// Whisper hears at most 30 seconds at once.
    private static let maxSamples = 30 * sampleRate

    private let lock = NSLock()
    private let converter = BufferConverter(
        format: AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 1)!
    )
    private var stored: [Float] = []

    var samples: [Float] {
        lock.withLock { stored }
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.withLock {
            guard let output = try? converter.convert(buffer), let data = output.floatChannelData?[0] else { return }
            stored.append(contentsOf: UnsafeBufferPointer(start: data, count: Int(output.frameLength)))
            if stored.count > Self.maxSamples { stored.removeFirst(stored.count - Self.maxSamples) }
        }
    }

    func removeFirst(_ count: Int) {
        lock.withLock { stored.removeFirst(min(count, stored.count)) }
    }
}
