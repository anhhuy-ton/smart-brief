//
//  AudioExtractor.swift
//  SmartBrief
//
//  Brings an imported file into the app's audio folder.
//  Audio files are copied as they are; video files have their audio
//  track exported to m4a, so the rest of the app only deals with audio.
//

import AVFoundation
import Foundation

nonisolated struct AudioExtractor: Sendable {
    static let audioExtensions: Set<String> = ["m4a", "mp3", "wav"]
    static let videoExtensions: Set<String> = ["mp4", "mov"]

    /// Application Support/Audio. Not in Caches, so iOS never deletes a Brief's audio.
    static var defaultAudioDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "Audio", directoryHint: .isDirectory)
    }

    let audioDirectory: URL

    init(audioDirectory: URL) {
        self.audioDirectory = audioDirectory
    }

    func importMedia(at source: URL) async throws -> ExtractedAudio {
        // URLs from fileImporter are security scoped; plain file URLs return false here.
        let didAccess = source.startAccessingSecurityScopedResource()
        defer { if didAccess { source.stopAccessingSecurityScopedResource() } }

        let ext = source.pathExtension.lowercased()
        let isAudio = Self.audioExtensions.contains(ext)
        guard isAudio || Self.videoExtensions.contains(ext) else {
            throw AudioExtractionError.unsupportedFormat(ext)
        }

        let asset = AVURLAsset(url: source)
        guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else {
            throw AudioExtractionError.noAudioTrack
        }

        try FileManager.default.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        let fileName = "\(UUID().uuidString).\(isAudio ? ext : "m4a")"
        let destination = audioDirectory.appending(path: fileName)

        do {
            if isAudio {
                try FileManager.default.copyItem(at: source, to: destination)
            } else {
                try await exportAudio(of: asset, to: destination)
            }
            let duration = try await AVURLAsset(url: destination).load(.duration).seconds
            return ExtractedAudio(fileName: fileName, duration: duration)
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    private func exportAudio(of asset: AVURLAsset, to destination: URL) async throws {
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw AudioExtractionError.exportFailed("Could not create an export session")
        }
        do {
            try await session.export(to: destination, as: .m4a)
        } catch {
            throw AudioExtractionError.exportFailed(error.localizedDescription)
        }
    }
}
