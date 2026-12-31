//
//  WaterBarView.swift
//  HDMV
//

import SwiftUI
import SwiftData
import HDMVCore

struct WaterBarView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("water.lastSelectedMl") private var selectedMl: Int = 250

    @Query private var todayLogs: [WaterLog]

    private let presets = [100, 200, 250, 300, 500]
    private let goalMl = WaterNotificationService.dailyGoalMl

    init() {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: .now)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? .distantFuture
        let toDeleteRaw = SyncStatus.toDelete.rawValue

        let predicate = #Predicate<WaterLog> { log in
            log.timeStart >= startOfDay && log.timeStart < endOfDay && log.syncStatusRaw != toDeleteRaw
        }
        let sort = [SortDescriptor(\WaterLog.timeStart, order: .reverse)]
        _todayLogs = Query(filter: predicate, sort: sort)
    }

    private var todayTotalMl: Int {
        todayLogs.reduce(0) { $0 + $1.amountMl }
    }

    private var progress: Double {
        guard goalMl > 0 else { return 0 }
        return min(1.0, Double(todayTotalMl) / Double(goalMl))
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: progress >= 1.0 ? "drop.fill" : "drop")
                    .foregroundStyle(.blue)
                Text("\(todayTotalMl) / \(goalMl) ml")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .monospacedDigit()

                Spacer()

                if let latest = todayLogs.first {
                    Button {
                        undo(latest)
                    } label: {
                        Label("Undo", systemImage: "arrow.uturn.backward")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 6) {
                ForEach(presets, id: \.self) { amount in
                    let isSelected = selectedMl == amount
                    Button {
                        selectedMl = amount
                    } label: {
                        Text("\(amount)")
                            .font(.caption)
                            .fontWeight(isSelected ? .semibold : .regular)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(isSelected ? Color.blue.opacity(0.18) : Color.clear)
                            .foregroundStyle(isSelected ? .blue : .primary)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isSelected ? Color.blue : Color.secondary.opacity(0.25), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    drink()
                } label: {
                    Text("Drink")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .layoutPriority(1)
            }
        }
        .padding(12)
        .background(
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Color(uiColor: .secondarySystemGroupedBackground)
                    Color.blue.opacity(0.08)
                        .frame(width: geo.size.width * progress)
                        .animation(.easeInOut(duration: 0.25), value: progress)
                }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.blue.opacity(0.65), lineWidth: 1.5)
        )
        .padding(.horizontal)
        .task(id: todayTotalMl) {
            await WaterNotificationService.shared.rescheduleReminders(todayTotalMl: todayTotalMl)
        }
    }

    private func drink() {
        let log = WaterLog(timeStart: .now, amountMl: selectedMl, syncStatus: .unsynced)
        modelContext.insert(log)
        try? modelContext.save()

        let updatedTotal = todayTotalMl + selectedMl
        Task {
            _ = await WaterNotificationService.shared.requestAuthorizationIfNeeded()
            await WaterNotificationService.shared.rescheduleReminders(todayTotalMl: updatedTotal)
            await AutoPushService.shared.triggerAutoPush(reason: "water logged")
        }
    }

    private func undo(_ log: WaterLog) {
        if log.rid == nil {
            modelContext.delete(log)
        } else {
            log.syncStatus = .toDelete
        }
        try? modelContext.save()

        Task {
            await WaterNotificationService.shared.rescheduleFromStore()
            await AutoPushService.shared.triggerAutoPush(reason: "water undone")
        }
    }
}
