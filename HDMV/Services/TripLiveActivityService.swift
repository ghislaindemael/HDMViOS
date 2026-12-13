//
//  TripLiveActivityService.swift
//  HDMV
//

import ActivityKit
import HDMVCore
import Foundation
import SwiftData

extension Notification.Name {
    static let tripDidStopFromLiveActivity = Notification.Name("tripDidStopFromLiveActivity")
}

@MainActor
final class TripLiveActivityService {
    static let shared = TripLiveActivityService()

    private init() {}

    /// Ensures the active Live Activity matches the single ongoing Trip in SwiftData (if any).
    func syncWithOngoingTrip(in context: ModelContext) async {
        let descriptor = FetchDescriptor<Trip>(
            predicate: #Predicate<Trip> { $0.timeEnd == nil },
            sortBy: [SortDescriptor(\.timeStart, order: .reverse)]
        )

        let ongoingTrip = (try? context.fetch(descriptor))?.first

        if let trip = ongoingTrip {
            await startOrUpdate(for: trip)
        } else {
            await endAllActivities()
        }
    }

    /// Stops any ongoing Trip (used by `StopTripIntent` from the Lock Screen / Dynamic Island).
    func stopOngoingTrip(in container: ModelContainer) async {
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<Trip>(
            predicate: #Predicate<Trip> { $0.timeEnd == nil },
            sortBy: [SortDescriptor(\.timeStart, order: .reverse)]
        )

        guard let ongoingTrips = try? context.fetch(descriptor), !ongoingTrips.isEmpty else {
            await endAllActivities()
            return
        }

        let now = Date.now
        for trip in ongoingTrips {
            trip.timeEnd = now > trip.timeStart ? now : trip.timeStart
            trip.markAsModified()
        }

        do {
            try context.save()
        } catch {
            print("Failed to save stopped trip from Live Activity: \(error)")
        }

        await endAllActivities()
        NotificationCenter.default.post(name: .tripDidStopFromLiveActivity, object: nil)
    }

    private func startOrUpdate(for trip: Trip) async {
        let state = makeContentState(for: trip)
        let content = ActivityContent(state: state, staleDate: nil)
        let existing = ActivityKit.Activity<TripActivityAttributes>.activities

        if let primary = existing.first {
            await primary.update(content)
            for extra in existing.dropFirst() {
                await extra.end(nil, dismissalPolicy: .immediate)
            }
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let identifier = trip.rid.map(String.init) ?? String(describing: trip.persistentModelID)
        let attributes = TripActivityAttributes(tripIdentifier: identifier)

        do {
            _ = try ActivityKit.Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
        } catch {
            print("Failed to start Trip Live Activity: \(error)")
        }
    }

    private func endAllActivities() async {
        let now = Date.now
        for activity in ActivityKit.Activity<TripActivityAttributes>.activities {
            var finalState = activity.content.state
            finalState.isStopped = true
            finalState.timeEnd = now > finalState.timeStart ? now : finalState.timeStart
            let finalContent = ActivityContent(state: finalState, staleDate: nil)
            await activity.end(finalContent, dismissalPolicy: .after(now.addingTimeInterval(1.2)))
        }
    }

    private func makeContentState(for trip: Trip) -> TripActivityAttributes.ContentState {
        let vehicleName = trip.vehicle?.name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (vehicleName?.isEmpty == false) ? vehicleName! : "Trip"

        var emoji: String?
        if let vehicleType = trip.vehicle?.type, vehicleType != .unset {
            emoji = vehicleType.icon
        }

        let sfSymbol: String
        if let vehicleType = trip.vehicle?.type {
            switch vehicleType {
                case .car, .coach: sfSymbol = "car.fill"
                case .feet: sfSymbol = "figure.walk"
                case .bike: sfSymbol = "bicycle"
                case .train, .tram, .metro, .funiculaire: sfSymbol = "tram.fill"
                case .bus: sfSymbol = "bus.fill"
                case .plane: sfSymbol = "airplane"
                case .boat: sfSymbol = "ferry.fill"
                default: sfSymbol = "location.fill"
            }
        } else {
            sfSymbol = "location.fill"
        }

        return TripActivityAttributes.ContentState(
            title: title,
            iconEmoji: emoji,
            sfSymbol: sfSymbol,
            timeStart: trip.timeStart
        )
    }
}
