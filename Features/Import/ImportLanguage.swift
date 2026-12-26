//
//  ImportLanguage.swift
//  SmartBrief
//

import Foundation

/// The languages v1 transcribes. The user picks one for each import.
enum ImportLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case vietnamese = "vi"

    var id: Self { self }

    var locale: Locale {
        Locale(identifier: rawValue)
    }

    var title: String {
        switch self {
        case .english: "English"
        case .vietnamese: "Tiếng Việt"
        }
    }

    static var deviceDefault: ImportLanguage {
        Locale.current.language.languageCode?.identifier == "vi" ? .vietnamese : .english
    }

    /// The language picked for the last recording, so the next one starts with a single tap.
    static var lastRecorded: ImportLanguage {
        get { UserDefaults.standard.string(forKey: "lastRecordedLanguage").flatMap(ImportLanguage.init) ?? .deviceDefault }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "lastRecordedLanguage") }
    }

    static func title(for locale: Locale) -> String {
        ImportLanguage(rawValue: locale.language.languageCode?.identifier ?? "")?.title ?? locale.identifier
    }
}
