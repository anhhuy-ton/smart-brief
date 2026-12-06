//
//  VideoFixture.swift
//  SmartBriefTests
//
//  Builds small video files at test time, so no binary video fixtures
//  need to live in the repo.
//

import AVFoundation
import Foundation

enum VideoFixture {
    /// A black 64×64 H.264 video with no audio track.
    static func makeSilentVideo(at url: URL, seconds: Int = 2) async throws {
        let size = 64
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: size,
            AVVideoHeightKey: size,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: size,
            kCVPixelBufferHeightKey as String: size,
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)

        let fps: Int32 = 10
        for frame in 0..<(seconds * Int(fps)) {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(for: .milliseconds(5))
            }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, try requirePool(adaptor), &buffer)
            guard let buffer else { throw CocoaError(.fileWriteUnknown) }
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps))
        }
        input.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed {
            throw writer.error ?? CocoaError(.fileWriteUnknown)
        }
    }

    /// A video whose audio track is the start of `audio`, cut to the video's length.
    static func makeVideo(at url: URL, audio: URL, seconds: Int = 2) async throws {
        let silent = url.deletingLastPathComponent().appending(path: "silent-\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: silent) }
        try await makeSilentVideo(at: silent, seconds: seconds)

        let videoAsset = AVURLAsset(url: silent)
        let audioAsset = AVURLAsset(url: audio)
        let duration = try await videoAsset.load(.duration)
        let range = CMTimeRange(start: .zero, duration: duration)

        let composition = AVMutableComposition()
        guard
            let videoSource = try await videoAsset.loadTracks(withMediaType: .video).first,
            let audioSource = try await audioAsset.loadTracks(withMediaType: .audio).first,
            let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
            let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw CocoaError(.fileReadUnknown) }
        try videoTrack.insertTimeRange(range, of: videoSource, at: .zero)
        try audioTrack.insertTimeRange(range, of: audioSource, at: .zero)

        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try await session.export(to: url, as: .mp4)
    }

    private static func requirePool(_ adaptor: AVAssetWriterInputPixelBufferAdaptor) throws -> CVPixelBufferPool {
        guard let pool = adaptor.pixelBufferPool else { throw CocoaError(.fileWriteUnknown) }
        return pool
    }
}
