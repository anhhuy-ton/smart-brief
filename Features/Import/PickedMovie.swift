//
//  PickedMovie.swift
//  SmartBrief
//
//  A video from the Photos picker, copied to a temporary file the app owns.
//  AudioExtractor then pulls its audio track into the app's audio folder.
//

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let folder = URL.temporaryDirectory.appending(path: "PickedMovies", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appending(path: "\(UUID().uuidString).\(received.file.pathExtension.lowercased())")
            try FileManager.default.copyItem(at: received.file, to: destination)
            return PickedMovie(url: destination)
        }
    }
}
