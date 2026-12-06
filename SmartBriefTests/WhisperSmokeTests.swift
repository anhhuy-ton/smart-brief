//
//  WhisperSmokeTests.swift
//  SmartBriefTests
//

import Foundation
import Testing
@testable import SmartBrief

private final class SmokeBundleToken {}

struct WhisperSmokeTests {
    @Test func transcribesShortClip() async throws {
        let url = try #require(Bundle(for: SmokeBundleToken.self).url(forResource: "clip-en-1min", withExtension: "m4a"))
        let locale = Locale(identifier: "en-US")
        let speech = WhisperKitTranscriber(modelName: "tiny")

        for try await progress in speech.prepareAsset(for: locale) {
            print("[smoke] progress \(Int(progress * 100))%")
        }

        var segments: [TranscriptSegment] = []
        for try await segment in speech.transcribe(fileAt: url, locale: locale) {
            segments.append(segment)
        }

        print("[smoke] " + segments.map(\.text).joined(separator: " "))
        #expect(!segments.isEmpty)
    }
}
    