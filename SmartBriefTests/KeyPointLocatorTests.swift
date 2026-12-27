//
//  KeyPointLocatorTests.swift
//  SmartBriefTests
//

import Foundation
import Testing
@testable import SmartBrief

struct KeyPointLocatorTests {
    private let lecture = [
        TranscriptSegment(text: "Welcome back, today we look at the cell.", start: 0, end: 5),
        TranscriptSegment(text: "The membrane decides what enters the cell.", start: 60, end: 66),
        TranscriptSegment(text: "Mitochondria turn sugar into energy.", start: 200, end: 206),
        TranscriptSegment(text: "Ribosomes build proteins in the cell.", start: 400, end: 406),
    ]

    @Test func findsThePassageThatSharesTheWords() {
        let locator = KeyPointLocator(segments: lecture)
        #expect(locator.start(of: "Mitochondria make energy from sugar") == 200)
        #expect(locator.start(of: "Proteins are built by ribosomes") == 400)
    }

    @Test func givesNoTimeWithoutAClearMatch() {
        let locator = KeyPointLocator(segments: lecture)
        #expect(locator.start(of: "Volcanoes erupt under the ocean") == nil)
        #expect(locator.start(of: "The economy of the French revolution") == nil)
        #expect(locator.start(of: "") == nil)
        #expect(KeyPointLocator(segments: []).start(of: "Mitochondria") == nil)
    }

    @Test func worksInVietnamese() {
        let locator = KeyPointLocator(segments: [
            TranscriptSegment(text: "Hôm nay ta học về quang hợp.", start: 0, end: 4),
            TranscriptSegment(text: "Diệp lục hấp thụ ánh sáng mặt trời.", start: 90, end: 95),
        ])
        #expect(locator.start(of: "Diệp lục hấp thụ ánh sáng") == 90)
    }
}
