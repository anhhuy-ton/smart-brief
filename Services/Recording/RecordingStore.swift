//
//  RecordingStore.swift
//  SmartBrief
//
//  Recordings that are not Briefs yet, one folder each:
//  <id>/session.json and <id>/part-000001.caf, part-000002.caf, …
//  The folder is only deleted once its Brief is saved, or when the user discards it.
//

import AVFoundation
import Foundation

nonisolated struct RecordingStore: Sendable {
    /// Application Support/Recordings. Not in Caches, so iOS never deletes a recording.
    static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "Recordings", directoryHint: .isDirectory)
    }

    private static let sessionFileName = "session.json"

    let directory: URL

    func folder(for id: UUID) -> URL {
        directory.appending(path: id.uuidString, directoryHint: .isDirectory)
    }

    func save(_ session: RecordingSession) throws {
        let folder = folder(for: session.id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(session).write(to: folder.appending(path: Self.sessionFileName), options: .atomic)
    }

    func delete(_ id: UUID) throws {
        try FileManager.default.removeItem(at: folder(for: id))
    }

    /// Finished and unfinished part files, in recording order.
    func parts(of id: UUID) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder(for: id), includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.pathExtension == SegmentedAudioWriter.partExtension }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// The number after the last part, so a continued recording never overwrites audio.
    func nextPartNumber(for id: UUID) -> Int {
        guard let name = parts(of: id).last?.deletingPathExtension().lastPathComponent,
              let number = Int(name.drop { !$0.isNumber }) else { return 1 }
        return number + 1
    }

    @concurrent
    func duration(of id: UUID) async -> TimeInterval {
        readableDuration(of: id)
    }

    /// Recordings left behind when the app closed, newest first. `excluded` is the one being recorded now.
    @concurrent
    func unfinished(excluding excluded: UUID? = nil) async -> [UnfinishedRecording] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return folders.compactMap { folder in
            guard let id = UUID(uuidString: folder.lastPathComponent), id != excluded else { return nil }
            let duration = readableDuration(of: id)
            guard duration > 0 else { return nil }
            return UnfinishedRecording(session: session(id, in: folder), duration: duration)
        }
        .sorted { $0.session.startedAt > $1.session.startedAt }
    }

    /// Joins the parts into one m4a in `audioDirectory`. The parts stay until `delete(_:)`.
    /// Joining the same recording again replaces the earlier result.
    @concurrent
    func join(_ id: UUID, into audioDirectory: URL) async throws -> ExtractedAudio {
        let fileManager = FileManager.default
        let fileName = "\(id.uuidString).m4a"
        let temporary = folder(for: id).appending(path: "joined.m4a")
        try? fileManager.removeItem(at: temporary)

        let frames: AVAudioFramePosition
        do {
            frames = try writeJoined(parts(of: id), to: temporary)
        } catch {
            try? fileManager.removeItem(at: temporary)
            throw error
        }

        try fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        let destination = audioDirectory.appending(path: fileName)
        try? fileManager.removeItem(at: destination)
        try fileManager.moveItem(at: temporary, to: destination)
        return ExtractedAudio(fileName: fileName, duration: Double(frames) / SegmentedAudioWriter.format.sampleRate)
    }

    private func writeJoined(_ parts: [URL], to destination: URL) throws -> AVAudioFramePosition {
        let output = try AVAudioFile(forWriting: destination, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: SegmentedAudioWriter.format.sampleRate,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ])
        defer { output.close() }

        var written: AVAudioFramePosition = 0
        for part in parts {
            try Task.checkCancellation()
            // A part cut off by a crash may not open. Skip it and keep everything else.
            guard let input = try? AVAudioFile(forReading: part), input.length > 0 else { continue }
            guard let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: 24_000) else {
                throw RecordingFailure.saveFailed
            }
            while input.framePosition < input.length {
                do { try input.read(into: buffer) } catch { break }
                guard buffer.frameLength > 0 else { break }
                try output.write(from: buffer)
                written += AVAudioFramePosition(buffer.frameLength)
            }
        }
        guard written > 0 else { throw RecordingFailure.noAudio }
        return written
    }

    private func readableDuration(of id: UUID) -> TimeInterval {
        parts(of: id).reduce(0) { total, part in
            guard let file = try? AVAudioFile(forReading: part) else { return total }
            return total + Double(file.length) / file.fileFormat.sampleRate
        }
    }

    /// Falls back to the folder's own details, so a damaged session file never hides the audio.
    private func session(_ id: UUID, in folder: URL) -> RecordingSession {
        if let data = try? Data(contentsOf: folder.appending(path: Self.sessionFileName)),
           let session = try? JSONDecoder().decode(RecordingSession.self, from: data), session.id == id {
            return session
        }
        let created = (try? folder.resourceValues(forKeys: [.creationDateKey]))?.creationDate
        return RecordingSession(id: id, startedAt: created ?? .now, locale: Locale(identifier: "en"))
    }
}
