//
//  SpeechLanguage.swift
//  SmartBrief
//

import Foundation

/// The languages v1 transcribes. The user picks one for each recording or import.
enum SpeechLanguage: String, CaseIterable, Identifiable {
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

    static var deviceDefault: SpeechLanguage {
        Locale.current.language.languageCode?.identifier == "vi" ? .vietnamese : .english
    }

    /// The language picked for the last recording, so the next one starts with a single tap.
    static var lastRecorded: SpeechLanguage {
        get { UserDefaults.standard.string(forKey: "lastRecordedLanguage").flatMap(SpeechLanguage.init) ?? .deviceDefault }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "lastRecordedLanguage") }
    }

    static func title(for locale: Locale) -> String {
        SpeechLanguage(rawValue: locale.language.languageCode?.identifier ?? "")?.title ?? locale.identifier
    }
}
