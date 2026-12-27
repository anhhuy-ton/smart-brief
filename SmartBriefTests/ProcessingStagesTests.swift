//
//  ProcessingStagesTests.swift
//  SmartBriefTests
//

import Foundation
import Testing
@testable import SmartBrief

struct ProcessingStagesTests {
    @Test func downloadShowsOnlyWhileTheModelDownloads() {
        let stages = ProcessingStages(.downloadingModel(0.4))
        #expect(stages.showsDownload)
        #expect(stages.download == .running)
        #expect(stages.extract == .waiting)
        #expect(stages.transcribe == .waiting)
        #expect(!ProcessingStages(.extracting).showsDownload)
    }

    @Test func extractingThenTranscribing() {
        #expect(ProcessingStages(.extracting) == ProcessingStages(showsDownload: false, download: .done, extract: .running, transcribe: .waiting))
        let transcribing = ProcessingStages(.transcribing(fraction: 0.5, duration: 60))
        #expect(transcribing.extract == .done)
        #expect(transcribing.transcribe == .running)
    }

    @Test func summarizingComesAfterTheTranscript() {
        let stages = ProcessingStages(.summarizing(fraction: 0.5))
        #expect(stages.transcribe == .done)
        #expect(stages.summarize == .running)
        #expect(ProcessingStages(.transcribing(fraction: 0.5, duration: 60)).summarize == .waiting)
    }

    @Test func finishedMarksEverythingDone() {
        let stages = ProcessingStages(.finished(briefID: UUID()))
        #expect(stages.extract == .done)
        #expect(stages.transcribe == .done)
        #expect(stages.summarize == .done)
    }

    @Test func failureWhilePreparingTheModelFailsTheDownloadRow() {
        let stages = ProcessingStages(.failed(.modelNotReady, step: .downloadModel, briefID: nil))
        #expect(stages.showsDownload)
        #expect(stages.download == .failed)
        #expect(stages.extract == .waiting)
        #expect(stages.transcribe == .waiting)
    }

    @Test func failureWhileExtractingFailsExtraction() {
        let stages = ProcessingStages(.failed(.noAudioTrack, step: .extractAudio, briefID: nil))
        #expect(!stages.showsDownload)
        #expect(stages.extract == .failed)
        #expect(stages.transcribe == .waiting)
    }

    @Test func failureWhileTranscribingFailsTranscription() {
        let stages = ProcessingStages(.failed(.cancelled, step: .transcribe, briefID: UUID()))
        #expect(stages.extract == .done)
        #expect(stages.transcribe == .failed)
    }

    @Test func progressTextShowsMinutesAndPercent() {
        #expect(ProcessingStages.progressText(fraction: 0.73, duration: 52 * 60) == "38 of 52 min · 73%")
        #expect(ProcessingStages.progressText(fraction: 0, duration: 30) == "0 of 1 min · 0%")
    }
}
