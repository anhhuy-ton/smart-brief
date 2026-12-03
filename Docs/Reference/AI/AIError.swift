import Foundation

nonisolated enum AIError: Error, Sendable, Equatable {
    case unavailable(UnavailableReason)
    case unsupportedLocale
    case contextWindowExceeded
    case contentBlocked
    case invalidOutput
    case unsupportedOutputType
    case engineFailure(String)
}
