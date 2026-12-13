//
//  MissingAgendaPanelView.swift
//  HDMV
//
//  Created by Ghislain Demael on 11.12.2026.
//

import SwiftUI
import HDMVCore
import SwiftData

struct MissingAgendaPanelView: View {
    private let lookbackDays: Int
    private let onSelectDay: (Date) -> Void
    
    @Query private var recentAgendaEntries: [AgendaEntry]
    
    init(
        lookbackDays: Int = 14,
        onSelectDay: @escaping (Date) -> Void
    ) {
        self.lookbackDays = max(1, lookbackDays)
        self.onSelectDay = onSelectDay
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let minDate = calendar.date(byAdding: .day, value: -self.lookbackDays, to: today) ?? today
        let minDateString = ISO8601DateFormatter.justDate.string(from: minDate)
        
        let predicate = #Predicate<AgendaEntry> { entry in
            entry.date >= minDateString
        }
        _recentAgendaEntries = Query(filter: predicate)
    }
    
    private var missedDays: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let filledDates = Set(
            recentAgendaEntries
                .filter { $0.isValid() }
                .map(\.date)
        )
        
        return (1...lookbackDays).compactMap { offset -> Date? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else {
                return nil
            }
            let key = ISO8601DateFormatter.justDate.string(from: day)
            return filledDates.contains(key) ? nil : day
        }
    }
    
    private func relativeDayLabel(for date: Date) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let daysAgo = calendar.dateComponents([.day], from: date, to: today).day ?? 0
        return daysAgo == 1 ? "Yesterday" : "\(daysAgo)d ago"
    }
    
    var body: some View {
        if !missedDays.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Missing Agenda", systemImage: "calendar.badge.exclamationmark")
                        .font(.headline)
                        .foregroundStyle(.indigo)
                    
                    Spacer()
                    
                    Text("Last \(lookbackDays)d")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                VStack(spacing: 0) {
                    ForEach(Array(missedDays.enumerated()), id: \.element) { index, day in
                        Button {
                            onSelectDay(day)
                        } label: {
                            HStack {
                                Text(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundStyle(.primary)
                                
                                Spacer()
                                
                                Text(relativeDayLabel(for: day))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        
                        if index < missedDays.count - 1 {
                            Divider()
                        }
                    }
                }
            }
            .padding()
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal)
        }
    }
}
