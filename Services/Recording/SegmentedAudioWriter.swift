//
//  SegmentedAudioWriter.swift
//  SmartBrief
//
//  Writes live audio as a row of short, finished files. If the app dies,
//  only the file being written can be lost, never the ones before it.
//

import AVFoundation
import Foundation

/// Called from the audio thread and read from the main actor, so a lock guards all state.
nonisolated final class SegmentedAudioWriter: @unchecked Sendable {
    /// Uncompressed, so the parts join without gaps. 24 kHz mono keeps speech clear at about 3 MB a minute.
    static let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 24_000, channels: 1, interleaved: true)!
    static let bytesPerSecond = 48_000
    static let partExtension = "caf"

    private let directory: URL
    private let framesPerPart: AVAudioFramePosition
    private let onFailure: @Sendable (any Error) -> Void

    private let lock = NSLock()
    private var nextPart: Int
    private var file: AVAudioFile?
    private var framesInPart: AVAudioFramePosition = 0
    private var totalFrames: AVAudioFramePosition = 0
    private var converter: AVAudioConverter?
    private var isClosed = false

    /// `onFailure` runs at most once, on the thread that called `append`. Nothing is written after it.
    init(
        directory: URL,
        firstPart: Int = 1,
        partDuration: TimeInterval = 5,
        onFailure: @escaping @Sendable (any Error) -> Void = { _ in }
    ) {
        self.directory = directory
        self.nextPart = firstPart
        self.framesPerPart = AVAudioFramePosition(partDuration * Self.format.sampleRate)
        self.onFailure = onFailure
    }

    /// Seconds written by this writer.
    var duration: TimeInterval {
        lock.withLock { Double(totalFrames) / Self.format.sampleRate }
    }

    /// Accepts any input format; it may change between calls, for example when a headset is plugged in.
    func append(_ buffer: AVAudioPCMBuffer) {
        let failure: (any Error)? = lock.withLock {
            guard !isClosed else { return nil }
            do {
                try write(try converted(buffer))
                return nil
            } catch {
                closePart()
                isClosed = true
                return error
            }
        }
        if let failure { onFailure(failure) }
    }

    /// Finishes the current file. Later calls to `append` are ignored.
    func close() {
        lock.withLock {
            closePart()
            isClosed = true
        }
    }

    static func partName(_ number: Int) -> String {
        String(format: "part-%06d.", number) + partExtension
    }

    private func write(_ buffer: AVAudioPCMBuffer) throws {
        guard buffer.frameLength > 0 else { return }
        let file = try file ?? openPart()
        try file.write(from: buffer)
        framesInPart += AVAudioFramePosition(buffer.frameLength)
        totalFrames += AVAudioFramePosition(buffer.frameLength)
        if framesInPart >= framesPerPart { closePart() }
    }

    private func openPart() throws -> AVAudioFile {
        let opened = try AVAudioFile(
            forWriting: directory.appending(path: Self.partName(nextPart)),
            settings: Self.format.settings,
            commonFormat: Self.format.commonFormat,
            interleaved: Self.format.isInterleaved
        )
        nextPart += 1
        file = opened
        return opened
    }

    private func closePart() {
        file?.close()
        file = nil
        framesInPart = 0
    }

    private func converted(_ buffer: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer {
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: Self.format)
            converter?.downmix = true
        }
        let ratio = Self.format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 64
        guard let converter, let output = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: capacity) else {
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
