//
//  RecordingStoreTests.swift
//  SmartBriefTests
//

import AVFoundation
import Foundation
import Testing
@testable import SmartBrief

struct RecordingStoreTests {
    private let audioDirectory: URL
    private let store: RecordingStore
    private let session = RecordingSession(startedAt: Date(timeIntervalSince1970: 1_800_000_000), locale: Locale(identifier: "vi"))

    init() throws {
        let work = FileManager.default.temporaryDirectory.appending(path: "RecordingStoreTests-\(UUID().uuidString)")
        audioDirectory = work.appending(path: "Audio")
        store = RecordingStore(directory: work.appending(path: "Recordings"))
        try store.save(session)
    }

    /// Writes one-second buffers. Without `close`, the last part is left open, as in a crash.
    @discardableResult
    private func record(seconds: Int, close: Bool = true, buffer: AVAudioPCMBuffer = ToneBuffer.make(seconds: 1)) -> SegmentedAudioWriter {
        let writer = SegmentedAudioWriter(directory: store.folder(for: session.id), firstPart: store.nextPartNumber(for: session.id))
        for _ in 0..<seconds { writer.append(buffer) }
        if close { writer.close() }
        return writer
    }

    @Test func splitsAudioIntoShortParts() {
        let writer = record(seconds: 12)
        #expect(store.parts(of: session.id).count == 3)
        #expect(abs(writer.duration - 12) < 0.05)
    }

    @Test func joinsAllPartsInOneFileWithoutLosingTime() async throws {
        record(seconds: 12)
        let audio = try await store.join(session.id, into: audioDirectory)

        #expect(abs(audio.duration - 12) < 0.05)
        let file = AVURLAsset(url: audioDirectory.appending(path: audio.fileName))
        #expect(abs(try await file.load(.duration).seconds - 12) < 0.2)
        #expect(store.parts(of: session.id).count == 3, "The parts stay until the Brief is saved")
    }

    @Test func joinedAudioIsNotSilent() async throws {
        record(seconds: 6)
        let audio = try await store.join(session.id, into: audioDirectory)
        let file = try AVAudioFile(forReading: audioDirectory.appending(path: audio.fileName))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 48_000))
        try file.read(into: buffer)
        let samples = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength))
        #expect((samples.max() ?? 0) > 0.4)
    }

    @Test func aCrashKeepsEveryFinishedPart() async throws {
        let crashed = record(seconds: 12, close: false)
        let found = try #require(await store.unfinished().first)
        #expect(found.session == session)
        #expect(found.duration >= 9.9, "Two finished parts of 5 s")

        let audio = try await store.join(session.id, into: audioDirectory)
        #expect(audio.duration >= 9.9)
        crashed.close()
    }

    @Test func aDamagedPartIsSkipped() async throws {
        record(seconds: 10)
        try Data("not audio".utf8).write(to: store.folder(for: session.id).appending(path: SegmentedAudioWriter.partName(3)))

        #expect(abs(try #require(await store.unfinished().first).duration - 10) < 0.05)
        #expect(abs(try await store.join(session.id, into: audioDirectory).duration - 10) < 0.05)
    }

    @Test func continuingAddsPartsAfterTheOldOnes() async throws {
        record(seconds: 7)
        let before = store.parts(of: session.id).count
        record(seconds: 6)
        #expect(store.parts(of: session.id).count > before)
        #expect(abs(try await store.join(session.id, into: audioDirectory).duration - 13) < 0.1)
    }

    @Test func theInputFormatMayChangeWhileRecording() {
        let writer = record(seconds: 2, close: false)
        // Microphones deliver about 0.1 s at a time.
        for _ in 0..<20 { writer.append(ToneBuffer.make(seconds: 0.1, sampleRate: 16_000)) }
        for _ in 0..<20 { writer.append(ToneBuffer.make(seconds: 0.1, sampleRate: 44_100, channels: 2)) }
        writer.close()
        #expect(abs(writer.duration - 6) < 0.05)
    }

    @Test func aDamagedSessionFileDoesNotHideTheAudio() async throws {
        record(seconds: 5)
        try Data("{".utf8).write(to: store.folder(for: session.id).appending(path: "session.json"))
        #expect(await store.unfinished().map(\.id) == [session.id])
    }

    @Test func theRunningRecordingIsNotListedAsUnfinished() async {
        record(seconds: 5)
        #expect(await store.unfinished(excluding: session.id).isEmpty)
    }

    @Test func joiningARecordingWithoutAudioFails() async {
        await #expect(throws: RecordingFailure.noAudio) {
            try await store.join(session.id, into: audioDirectory)
        }
    }

    @Test func reportsAWriteFailureOnce() {
        final class Counter: @unchecked Sendable { var value = 0 }
        let failures = Counter()
        let writer = SegmentedAudioWriter(directory: URL(filePath: "/does/not/exist")) { _ in failures.value += 1 }
        writer.append(ToneBuffer.make(seconds: 1))
        writer.append(ToneBuffer.make(seconds: 1))
        #expect(failures.value == 1)
        #expect(writer.duration == 0)
    }

    @Test(arguments: [
        (Int64(100_000_000), RecordingSpace.Level.full),
        (Int64(300_000_000), .low),
        (Int64(5_000_000_000), .enough),
    ])
    func judgesFreeSpace(freeBytes: Int64, level: RecordingSpace.Level) {
        #expect(RecordingSpace { freeBytes }.level == level)
    }
}
