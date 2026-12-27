//
//  ProcessingStages.swift
//  SmartBrief
//
//  Turns the import state into the status of each step on the Processing screen.
//

import Foundation

struct ProcessingStages: Equatable {
    let showsDownload: Bool
    let download: ProcessingStageStatus
    let extract: ProcessingStageStatus
    let transcribe: ProcessingStageStatus
    let summarize: ProcessingStageStatus

    init(
        showsDownload: Bool,
        download: ProcessingStageStatus,
        extract: ProcessingStageStatus,
        transcribe: ProcessingStageStatus,
        summarize: ProcessingStageStatus = .waiting
    ) {
        self.showsDownload = showsDownload
        self.download = download
        self.extract = extract
        self.transcribe = transcribe
        self.summarize = summarize
    }

    init(_ state: ImportState) {
        switch state {
        case .idle:
            self.init(showsDownload: false, download: .waiting, extract: .waiting, transcribe: .waiting)
        case .downloadingModel:
            self.init(showsDownload: true, download: .running, extract: .waiting, transcribe: .waiting)
        case .extracting:
            self.init(showsDownload: false, download: .done, extract: .running, transcribe: .waiting)
        case .transcribing:
            self.init(showsDownload: false, download: .done, extract: .done, transcribe: .running)
        case .summarizing:
            self.init(showsDownload: false, download: .done, extract: .done, transcribe: .done, summarize: .running)
        case .finished:
            self.init(showsDownload: false, download: .done, extract: .done, transcribe: .done, summarize: .done)
        case .failed(_, .downloadModel, _):
            self.init(showsDownload: true, download: .failed, extract: .waiting, transcribe: .waiting)
        case .failed(_, .extractAudio, _):
            self.init(showsDownload: false, download: .done, extract: .failed, transcribe: .waiting)
        case .failed(_, .transcribe, _):
            self.init(showsDownload: false, download: .done, extract: .done, transcribe: .failed)
        }
    }

    /// "38 of 52 min · 73%". Minutes round up so a short clip reads "of 1 min".
    static func progressText(fraction: Double, duration: TimeInterval) -> String {
        let totalMinutes = max(1, Int((duration / 60).rounded(.up)))
        let doneMinutes = min(Int((fraction * duration / 60).rounded()), totalMinutes)
        let percent = Int((fraction * 100).rounded())
        return String(localized: "\(doneMinutes) of \(totalMinutes) min · \(percent)%")
    }
}
