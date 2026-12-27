//
//  StorageService.swift
//  SmartBrief
//
//  Measures the app's folders and empties the one that is safe to empty.
//

import Foundation

nonisolated struct StorageService: Sendable {
    let audioDirectory: URL
    let recordingsDirectory: URL
    let modelsDirectory: URL
    /// Mostly Core ML's compiled copies of the speech model. The system makes them again when needed,
    /// but leaves old copies behind, so this can outgrow the model itself.
    let cachesDirectory: URL

    @concurrent
    func usage(of speechModels: [SpeechModel] = []) async -> StorageUsage {
        let audioFiles = sizes(in: audioDirectory)
        return StorageUsage(
            audio: audioFiles.values.reduce(0, +),
            unfinishedRecordings: size(of: recordingsDirectory),
            models: size(of: modelsDirectory),
            temporary: size(of: cachesDirectory),
            modelSizes: Dictionary(
                speechModels.map { ($0.id, $0.folder.map(size) ?? 0) },
                uniquingKeysWith: { first, _ in first }
            ),
            audioFiles: audioFiles
        )
    }

    /// Empties the caches folder but keeps the folder itself.
    @concurrent
    func clearTemporaryFiles() async throws {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: cachesDirectory.path) else { return }
        var firstError: (any Error)?
        for item in try fileManager.contentsOfDirectory(at: cachesDirectory, includingPropertiesForKeys: nil) {
            // The system may hold on to one item; still remove the others.
            do { try fileManager.removeItem(at: item) } catch { firstError = firstError ?? error }
        }
        if let firstError { throw firstError }
    }

    private func sizes(in directory: URL) -> [String: Int64] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return Dictionary(files.map { ($0.lastPathComponent, fileSize($0)) }, uniquingKeysWith: { first, _ in first })
    }

    private func size(of directory: URL) -> Int64 {
        let files = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.totalFileAllocatedSizeKey])
        var total: Int64 = 0
        while let file = files?.nextObject() as? URL { total += fileSize(file) }
        return total
    }

    /// Space taken on disk, like the number in the iPhone's own storage settings. Folders count as 0.
    private func fileSize(_ url: URL) -> Int64 {
        Int64((try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0)
    }
}
