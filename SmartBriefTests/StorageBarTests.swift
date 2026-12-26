//
//  StorageBarTests.swift
//  SmartBriefTests
//

import CoreGraphics
import Testing
@testable import SmartBrief

struct StorageBarTests {
    private func widths(_ sizes: [Int64], in width: CGFloat = 304) -> [CGFloat] {
        StorageBar.widths(for: sizes, in: width, gap: 2, minimum: 8)
    }

    @Test func splitsBySize() {
        #expect(widths([100, 200, 300]) == [50, 100, 150])
    }

    @Test func keepsTinyPartsVisibleAndFillsTheBar() {
        let result = widths([438_000, 1_700_000_000, 1_620_000_000])
        #expect(result[0] == 8)
        #expect(result[1] > result[2])
        #expect(abs(result.reduce(0, +) - 300) < 0.001)
    }

    @Test func handlesOneOrNoPart() {
        #expect(widths([5]) == [304])
        #expect(widths([]).isEmpty)
    }

    @Test func survivesNoWidth() {
        #expect(widths([1, 2], in: 0) == [0, 0])
    }
}
