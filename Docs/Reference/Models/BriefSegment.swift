//
//  BriefSegment.swift
//  SmartBrief
//
//  The saved form of a TranscriptSegment. It has its own name because
//  AI/Speech/TranscriptSegment is the provider-neutral value type.
//

import Foundation
import SwiftData

@Model
final class BriefSegment {
    var text: String
    var start: TimeInterval
    var end: TimeInterval
    var brief: Brief?

    init(text: String, start: TimeInterval, end: TimeInterval) {
        self.text = text
        self.start = start
        self.end = end
    }

    convenience init(_ segment: TranscriptSegment) {
        self.init(text: segment.text, start: segment.start, end: segment.end)
    }
}
