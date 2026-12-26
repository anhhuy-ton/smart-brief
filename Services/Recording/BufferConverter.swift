//
//  BufferConverter.swift
//  SmartBrief
//

import AVFoundation
import Foundation

/// Turns microphone buffers of any format into one fixed format.
/// The input may change between calls. Not thread-safe: the owner guards it.
nonisolated final class BufferConverter {
    let format: AVAudioFormat
    private var converter: AVAudioConverter?

    init(format: AVAudioFormat) {
        self.format = format
    }

    func convert(_ buffer: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer {
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: format)
            converter?.downmix = true
        }
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 64
        guard let converter, let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
            throw RecordingFailure.writeFailed
        }

        var isConsumed = false
        var conversionError: NSError?
        let status = converter.convert(to: output, error: &conversionError) { _, inputStatus in
            guard !isConsumed else {
                inputStatus.pointee = .noDataNow
                return nil
            }
            isConsumed = true
            inputStatus.pointee = .haveData
            return buffer
        }
        if status == .error { throw conversionError ?? RecordingFailure.writeFailed }
        return output
    }
}
