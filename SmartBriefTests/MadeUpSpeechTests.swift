//
//  MadeUpSpeechTests.swift
//  SmartBriefTests
//

import Testing
@testable import SmartBrief

struct MadeUpSpeechTests {
    /// Written by Whisper large-v3 on 2026-12-27 for silence, faint noise and intro music.
    @Test(arguments: [
        ("Thank you.", 22.5),
        ("Cảm ơn các bạn đã theo dõi.", 22.5),
        ("Hãy subscribe cho kênh Ghiền Mì Gõ Để không bỏ lỡ những video hấp dẫn", 30),
    ])
    func dropsStockPhrasesSpreadOverSilence(text: String, duration: Double) {
        #expect(MadeUpSpeech.isLikely(text, lasting: duration))
    }

    @Test func keepsAThankYouThatWasReallySaid() {
        #expect(!MadeUpSpeech.isLikely("Thank you.", lasting: 1))
        #expect(!MadeUpSpeech.isLikely("Cảm ơn các bạn đã theo dõi.", lasting: 2))
    }

    @Test func keepsOtherWordsHoweverSlow() {
        #expect(!MadeUpSpeech.isLikely("Mở đề", lasting: 28))
    }
}
