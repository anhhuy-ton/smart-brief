//
//  AudioExtractorTests.swift
//  SmartBriefTests
//

import AVFoundation
import Foundation
import Testing
@testable import SmartBrief

private final class AudioExtractorBundleToken {}

struct AudioExtractorTests {
    private let workDirectory: URL
    private let audioDirectory: URL
    private let extractor: AudioExtractor

    init() {
        workDirectory = FileManager.default.temporaryDirectory.appending(path: "AudioExtractorTests-\(UUID().uuidString)")
        audioDirectory = workDirectory.appending(path: "Audio")
        extractor = AudioExtractor(audioDirectory: audioDirectory)
    }

    private func clipURL() throws -> URL {
        try #require(Bundle(for: AudioExtractorBundleToken.self).url(forResource: "clip-en-1min", withExtension: "m4a"))
    }

    private func sourceFile(named name: String) throws -> URL {
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        return workDirectory.appending(path: name)
    }

    private func savedFiles() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: audioDirectory.path())) ?? []
    }

    @Test func copiesAnAudioFileIntoTheAudioFolder() async throws {
        let clip = try clipURL()
        let result = try await extractor.importMedia(at: clip)

        #expect(result.fileName.hasSuffix(".m4a"))
        #expect(savedFiles() == [result.fileName])
        #expect(FileManager.default.fileExists(atPath: clip.path()), "The source must not be moved")
        #expect((9...12).contains(result.duration), "clip-en-1min.m4a is about 10.5 s long")
    }

    @Test func eachImportGetsItsOwnFileName() async throws {
        let first = try await extractor.importMedia(at: clipURL())
        let second = try await extractor.importMedia(at: clipURL())
        #expect(first.fileName != second.fileName)
        #expect(savedFiles().count == 2)
    }

    @Test func acceptsUppercaseExtensions() async throws {
        let source = try sourceFile(named: "CLIP.M4A")
        try FileManager.default.copyItem(at: clipURL(), to: source)

        let result = try await extractor.importMedia(at: source)
        #expect(result.fileName.hasSuffix(".m4a"))
    }

    @Test func extractsTheAudioTrackFromAVideo() async throws {
        let video = try sourceFile(named: "talk.mp4")
        try await VideoFixture.makeVideo(at: video, audio: clipURL(), seconds: 2)

        let result = try await extractor.importMedia(at: video)

        #expect(result.fileName.hasSuffix(".m4a"))
        #expect((1.5...2.5).contains(result.duration))
        let saved = AVURLAsset(url: audioDirectory.appending(path: result.fileName))
        #expect(try await saved.loadTracks(withMediaType: .audio).count == 1)
        #expect(try await saved.loadTracks(withMediaType: .video).isEmpty)
    }

    @Test func rejectsAVideoWithoutSound() async throws {
        let video = try sourceFile(named: "silent.mov")
        try await VideoFixture.makeSilentVideo(at: video)

        await #expect(throws: AudioExtractionError.noAudioTrack) {
            try await extractor.importMedia(at: video)
        }
        #expect(savedFiles().isEmpty)
    }

    @Test func rejectsUnsupportedFormats() async throws {
        let text = try sourceFile(named: "notes.txt")
        try Data("hello".utf8).write(to: text)

        await #expect(throws: AudioExtractionError.unsupportedFormat("txt")) {
            try await extractor.importMedia(at: text)
        }
        #expect(savedFiles().isEmpty)
    }
}
