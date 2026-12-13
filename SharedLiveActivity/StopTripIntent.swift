//
//  StopTripIntent.swift
//  HDMV
//

import AppIntents
import Foundation

@MainActor
final class TripLiveActivityCoordinator {
    static let shared = TripLiveActivityCoordinator()

    var onStopTrip: (@MainActor () async -> Void)?

    private init() {}

    func stopOngoingTrip() async {
        await onStopTrip?()
    }
}

struct StopTripIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop Trip"
    static var description = IntentDescription("Stops the currently ongoing trip.")
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @MainActor
    func perform() async throws -> some IntentResult {
        await TripLiveActivityCoordinator.shared.stopOngoingTrip()
        return .result()
    }
}
