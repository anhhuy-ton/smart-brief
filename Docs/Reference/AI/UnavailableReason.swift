import Foundation

nonisolated enum UnavailableReason: Sendable, Equatable {
    case unsupportedDevice
    case unsupportedLocale
    case disabledByUser
    case modelNotReady
}
