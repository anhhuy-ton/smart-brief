//
//  LiveTranscript.swift
//  SmartBrief
//
//  Rough text while the recording screen is open. It is only for show:
//  the real transcript is always made from the saved audio.
//

import Combine
import Foundation

@MainActor
final class LiveTranscript: ObservableObject {
    /// Finished sentences, newest last.
    @Published private(set) var settled: [String] = []
    /// The sentence being spoken. It changes as more is heard.
    @Published private(set) var current = ""

    private static let maxSettled = 3

    private let audio: LiveAudio
    private let transcriber: any SpeechTranscribing
    private let pause: Duration

    init(audio: LiveAudio, transcriber: any SpeechTranscribing, pause: Duration = .seconds(1)) {
        self.audio = audio
        self.transcriber = transcriber
        self.pause = pause
    }

    /// Runs until cancelled. Shows nothing if the model is not on this iPhone yet: class is no time to download it.
    func run(locale: Locale) async {
        settled = []
        current = ""
        guard await transcriber.availability(for: locale) == .available, !Task.isCancelled else { return }

        let window = SpeechWindow()
        audio.attach(window)
        defer { audio.detach(window) }

        var heard = 0
        var rest = pause
        while !Task.isCancelled {
            try? await Task.sleep(for: rest)
            guard !Task.isCancelled else { return }
            let samples = window.samples
            guard samples.count != heard else { continue }
            heard = samples.count

            let speech = SpeechActivity(samples)
            guard speech.hasSpeech else {
                // Whisper makes up sentences for silence, so it never hears any.
                let extra = samples.count - SpeechWindow.sampleRate / 2
                if extra > 0 { window.removeFirst(extra) }
                continue
            }

            let started = ContinuousClock.now
            let text = (try? await transcriber.transcribe(samples: samples, locale: locale)) ?? ""
            guard !Task.isCancelled else { return }
            // Rest at least as long as the work took, to keep the iPhone cool.
            rest = max(pause, ContinuousClock.now - started)

            if speech.isSentenceOver {
                window.removeFirst(samples.count)
                heard = 0
                current = ""
                if !text.isEmpty { settled = (settled + [text]).suffix(Self.maxSettled) }
            } else {
                current = text
            }
        }
    }
}

/// Finds speech and pauses by loudness, in steps of 0.1 seconds.
nonisolated struct SpeechActivity {
    let hasSpeech: Bool
    /// The speaker paused, or has talked for so long that the text must move on.
    let isSentenceOver: Bool

    private static let step = SpeechWindow.sampleRate / 10
    private static let threshold: Float = -42
    private static let minLoudSteps = 3
    private static let pauseSteps = 6
    private static let maxSteps = 150

    init(_ samples: [Float]) {
        let loud = stride(from: 0, to: samples.count, by: Self.step).map { start in
            Loudness.decibels(samples[start..<min(start + Self.step, samples.count)]) > Self.threshold
        }
        hasSpeech = loud.count(where: { $0 }) >= Self.minLoudSteps
        let isPaused = loud.count >= Self.pauseSteps && !loud.suffix(Self.pauseSteps).contains(true)
        isSentenceOver = hasSpeech && (isPaused || loud.count >= Self.maxSteps)
    }
}
