//
//  Brief.swift
//  SmartBrief
//

import Foundation
import SwiftData

@Model
final class Brief {
    var id: UUID
    var title: String
    var createdAt: Date
    var duration: TimeInterval
    /// Stored as raw strings so #Predicate can filter on them.
    var sourceRaw: String
    var statusRaw: String
    var localeIdentifier: String
    /// File name inside the app's audio folder. Never an absolute path:
    /// the app container path changes between installs and updates.
    var audioFileName: String?
    /// Raw value of `ImportFailure`, so the message is localized when shown, not when saved.
    var failureRaw: String?
    /// A `LectureSummary` as JSON, so its shape can change without a database migration.
    var summaryData: Data?
    /// Raw value of `SummaryFailure`.
    var summaryFailureRaw: String?
    /// A `Quiz` as JSON, like the summary.
    var quizData: Data?

    @Relationship(deleteRule: .cascade, inverse: \BriefSegment.brief)
    var segments: [BriefSegment] = []

    init(
        title: String,
        source: BriefSource,
        locale: Locale,
        duration: TimeInterval = 0,
        createdAt: Date = .now
    ) {
        self.id = UUID()
        self.title = title
        self.createdAt = createdAt
        self.duration = duration
        self.sourceRaw = source.rawValue
        self.statusRaw = BriefStatus.importing.rawValue
        self.localeIdentifier = locale.identifier
    }

    var source: BriefSource {
        BriefSource(rawValue: sourceRaw) ?? .file
    }

    var status: BriefStatus {
        get { BriefStatus(rawValue: statusRaw) ?? .failed }
        set { statusRaw = newValue.rawValue }
    }

    var failure: ImportFailure? {
        failureRaw.flatMap(ImportFailure.init(rawValue:))
    }

    var summary: LectureSummary? {
        get { summaryData.flatMap { try? JSONDecoder().decode(LectureSummary.self, from: $0) } }
        set { summaryData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var summaryFailure: SummaryFailure? {
        get { summaryFailureRaw.flatMap(SummaryFailure.init(rawValue:)) }
        set { summaryFailureRaw = newValue?.rawValue }
    }

    var quiz: Quiz? {
        get { quizData.flatMap { try? JSONDecoder().decode(Quiz.self, from: $0) } }
        set { quizData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var locale: Locale {
        Locale(identifier: localeIdentifier)
    }

    /// SwiftData does not keep the order of a to-many relationship.
    var orderedSegments: [BriefSegment] {
        segments.sorted { $0.start < $1.start }
    }

    var transcriptText: String {
        orderedSegments.map(\.text).joined(separator: " ")
    }

    func append(_ segment: TranscriptSegment) {
        segments.append(BriefSegment(segment))
    }

    func markFailed(_ failure: ImportFailure) {
        status = .failed
        failureRaw = failure.rawValue
    }

    /// Clears the old attempt so the import can run again.
    func resetForRetry() {
        for segment in segments {
            modelContext?.delete(segment)
        }
        segments.removeAll()
        failureRaw = nil
        summary = nil
        summaryFailure = nil
        quiz = nil
        status = .importing
    }

    func audioURL(in directory: URL) -> URL? {
        audioFileName.map { directory.appending(path: $0) }
    }
}
