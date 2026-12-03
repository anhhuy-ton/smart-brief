import Foundation

nonisolated enum ProviderAvailability: Sendable, Equatable {
    case available
    case needsDownload
    case unavailable(UnavailableReason)
}
