//
//  WaterNotificationService.swift
//  HDMV
//

import Foundation
import HDMVCore
import SwiftData
import UserNotifications

@MainActor
final class WaterNotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = WaterNotificationService()

    struct Milestone: Sendable {
        let hour: Int
        let minute: Int
        let targetMl: Int
        let title: String
    }

    static let dailyGoalMl = 2000
    static let quickAddMl = 250

    /// Milestone schedule: 1 L by 14:00, 2 L by 20:00, final nudge for 2 L at 22:00.
    static let milestones: [Milestone] = [
        Milestone(hour: 14, minute: 0, targetMl: 1000, title: "Halfway check 💧"),
        Milestone(hour: 20, minute: 0, targetMl: 2000, title: "Evening water check 💧"),
        Milestone(hour: 22, minute: 0, targetMl: 2000, title: "Last call for water! 💧")
    ]

    private static let categoryId = "WATER_REMINDER"
    private nonisolated static let quickAddActionId = "WATER_QUICK_ADD_250"
    private static let idPrefix = "hdmv.water."

    private var modelContainer: ModelContainer?
    private let center = UNUserNotificationCenter.current()

    private override init() {
        super.init()
    }

    func configure(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
        center.delegate = self

        let quickAdd = UNNotificationAction(
            identifier: Self.quickAddActionId,
            title: "+\(Self.quickAddMl) ml",
            options: []
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryId,
            actions: [quickAdd],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }

    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        default:
            return false
        }
    }

    func rescheduleReminders(todayTotalMl: Int, now: Date = .now) async {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
                || settings.authorizationStatus == .ephemeral else {
            return
        }

        let pending = await center.pendingNotificationRequests()
        let waterIds = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.idPrefix) }
        if !waterIds.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: waterIds)
        }

        let calendar = Calendar.current

        // Schedule remaining milestones for today whose target hasn't been reached yet
        for milestone in Self.milestones {
            guard todayTotalMl < milestone.targetMl,
                  let fireDate = calendar.date(
                    bySettingHour: milestone.hour,
                    minute: milestone.minute,
                    second: 0,
                    of: now
                  ),
                  fireDate > now else { continue }

            let remainingForMilestone = milestone.targetMl - todayTotalMl
            let content = UNMutableNotificationContent()
            content.title = milestone.title
            if todayTotalMl == 0 {
                content.body = "You haven't logged any water yet — aim for \(milestone.targetMl) ml."
            } else {
                content.body = "You're at \(todayTotalMl) / \(milestone.targetMl) ml — \(remainingForMilestone) ml to go."
            }
            content.sound = .default
            content.categoryIdentifier = Self.categoryId

            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(
                identifier: "\(Self.idPrefix)today.\(milestone.hour).\(milestone.minute)",
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }

        // Always keep tomorrow's generic fallback reminders scheduled
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            for milestone in Self.milestones {
                guard let fireDate = calendar.date(
                    bySettingHour: milestone.hour,
                    minute: milestone.minute,
                    second: 0,
                    of: tomorrow
                ) else { continue }

                let content = UNMutableNotificationContent()
                content.title = milestone.title
                content.body = "Don't forget your \(milestone.targetMl) ml checkpoint today!"
                content.sound = .default
                content.categoryIdentifier = Self.categoryId

                let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(Self.idPrefix)tomorrow.\(milestone.hour).\(milestone.minute)",
                    content: content,
                    trigger: trigger
                )
                try? await center.add(request)
            }
        }
    }

    func rescheduleFromStore() async {
        guard let context = modelContainer?.mainContext else { return }
        let total = Self.todayTotal(in: context)
        await rescheduleReminders(todayTotalMl: total)
    }

    static func todayTotal(in context: ModelContext, now: Date = .now) -> Int {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: now)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else { return 0 }
        let toDeleteRaw = SyncStatus.toDelete.rawValue

        let predicate = #Predicate<WaterLog> {
            $0.timeStart >= startOfDay && $0.timeStart < endOfDay && $0.syncStatusRaw != toDeleteRaw
        }
        let descriptor = FetchDescriptor<WaterLog>(predicate: predicate)
        let logs = (try? context.fetch(descriptor)) ?? []
        return logs.reduce(0) { $0 + $1.amountMl }
    }

    // MARK: - UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == Self.quickAddActionId else { return }
        await MainActor.run {
            guard let context = self.modelContainer?.mainContext else { return }
            let log = WaterLog(timeStart: .now, amountMl: Self.quickAddMl, syncStatus: .unsynced)
            context.insert(log)
            try? context.save()
            let total = Self.todayTotal(in: context)
            Task {
                await self.rescheduleReminders(todayTotalMl: total)
                await AutoPushService.shared.triggerAutoPush(reason: "water quick-add notification")
            }
        }
    }
}
