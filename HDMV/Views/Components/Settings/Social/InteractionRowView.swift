//
//  InteractionRowView.swift
//  HDMV
//
//  Created by Ghislain Demael on 29.06.2025.
//

import SwiftUI
import HDMVCore
import SwiftData

struct InteractionRowView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<DataLogOption> { $0.archived == false })
    private var allOptions: [DataLogOption]
    
    private var globalInteractionOptions: [DataLogOption] {
        allOptions.filter { $0.config?.isForInteraction == true }
    }
    
    let interaction: Interaction
    let selectedDate: Date?
    let onEnd: (() -> Void)?
    let showParentBadge: Bool
    
    init(interaction: Interaction, selectedDate: Date? = nil, showParentBadge: Bool = false, onEnd: (() -> Void)? = nil) {
        self.interaction = interaction
        self.selectedDate = selectedDate
        self.showParentBadge = showParentBadge
        self.onEnd = onEnd
    }
    
    var body: some View {
        content
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.primaryBackground)
            )
    }
    
    @ViewBuilder
    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            
            HStack {
                let peopleNotes = interaction.decodedLogDetails?.peopleNotes
                let hasPeopleNotes = peopleNotes?.isEmpty == false
                HStack(spacing: 4) {
                    if !interaction.persons.isEmpty || !hasPeopleNotes {
                        Label(interaction.persons.formattedNames(), systemImage: interaction.persons.count > 1 ? "person.2.fill" : "person.fill")
                            .font(.headline)
                            .foregroundStyle((interaction.persons.isEmpty || interaction.persons.contains(where: { $0.isTodo })) ? .red : .primary)
                    } else {
                        Image(systemName: "person.fill")
                            .foregroundStyle(.secondary)
                    }
                    if let notes = peopleNotes, !notes.isEmpty {
                        Text(interaction.persons.isEmpty ? notes : "(+ \(notes))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .italic()
                    }
                }
                Spacer()
                SyncStatusIndicator(status: interaction.syncStatus)
            }
            
            HStack {
                DateRangeDisplayView(
                    startDate: interaction.timeStart,
                    endDate: interaction.timeEnd,
                    selectedDate: selectedDate ?? interaction.timeStart,
                    startTimeZone: interaction.resolvedStartTimeZone(in: modelContext),
                    endTimeZone: interaction.resolvedEndTimeZone(in: modelContext)
                )
            }
            
            if !interaction.timed {
                HStack() {
                    Image(systemName: "clock.badge.xmark")
                        .foregroundStyle(.red)
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.red)
                        .frame(maxWidth: .infinity, minHeight: 8, maxHeight: 8)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 1)
            } else if interaction.percentage != 100 {
                GradientPercentageBarView(percentage: Double(interaction.percentage))
                    .frame(height: 10)
            }
            
            if let details = interaction.details, !details.isEmpty {
                Text(details)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.secondaryBackground)
                    )
                    .foregroundColor(Color.primary)
                    .font(.body)
            }
            
            if showParentBadge {
                ParentBadgeRowView(parentInstance: interaction.parentInstance, parentTrip: interaction.parentTrip)
            }
            
            LifeContextsDisplayView(contextRids: interaction.contextRids)
            
            optionsPillsView
            
            if interaction.timeEnd == nil, let onEnd = onEnd {
                EndItemButton(title: "End Interaction", action: onEnd)
            }
        }
    }
    
    // MARK: - Options Pills View
    @ViewBuilder
    private var optionsPillsView: some View {
        let engine = DynamicOptionsLayoutEngine(
            mappings: [],
            globalOptions: globalInteractionOptions,
            decodedOptions: interaction.decodedLogDetails?.options,
            modelContext: interaction.modelContext
        )
        let layoutView = engine.renderAll()
        
        VStack(alignment: .leading, spacing: 4) {
            layoutView
        }
    }
}
