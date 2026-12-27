//
//  WhisperModelName.swift
//  SmartBrief
//

import Foundation

nonisolated enum WhisperModelName {
    /// "openai_whisper-large-v3-v20240930" becomes "Whisper Large v3 Turbo".
    static func readable(_ id: String) -> String {
        var name = id.replacingOccurrences(of: "openai_whisper-", with: "")
        // OpenAI released Turbo under its date.
        let isTurbo = name.contains("v20240930") || name.contains("turbo")
        name = name.replacingOccurrences(of: "-v20240930", with: "")
        // What follows an underscore says how the files were packed, for example "_626MB".
        name = String(name.prefix { $0 != "_" }).replacingOccurrences(of: ".en", with: "")
        let words = name.split(separator: "-").map { $0.wholeMatch(of: /v\d+/) == nil ? $0.capitalized : String($0) }
        return (["Whisper"] + words + (isTurbo ? ["Turbo"] : [])).joined(separator: " ")
    }

    static func isEnglishOnly(_ id: String) -> Bool {
        id.contains(".en")
    }
}
