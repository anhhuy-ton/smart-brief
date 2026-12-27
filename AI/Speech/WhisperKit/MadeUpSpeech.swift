//
//  MadeUpSpeech.swift
//  SmartBrief
//
//  Whisper writes stock phrases from video subtitles when nobody speaks,
//  and reports high confidence for them. They stand out in another way:
//  a few words spread over many seconds.
//

import Foundation

nonisolated enum MadeUpSpeech {
    /// Real speech runs at 10 or more characters a second, in English and Vietnamese.
    private static let slowestSpeech = 5.0

    private static let phrases = [
        "thank you",
        "thanks for watching",
        "please subscribe",
        "subscribe to",
        "subtitles by",
        "see you next time",
        "subscribe cho kênh",
        "đăng ký kênh",
        "cảm ơn các bạn đã theo dõi",
        "cảm ơn các bạn đã xem",
        "hẹn gặp lại các bạn",
    ]

    /// Both signs are needed: a lecturer may really say "thank you", and may really speak slowly.
    static func isLikely(_ text: String, lasting duration: TimeInterval) -> Bool {
        guard duration > 0, Double(text.count) / duration < slowestSpeech else { return false }
        let lowercased = text.lowercased()
        return phrases.contains { lowercased.contains($0) }
    }
}
