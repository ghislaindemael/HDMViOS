//
//  ActivityInstanceRowView.swift
//  HDMV
//
//  Created by Ghislain Demael on 01.08.2025.
//

import SwiftUI
import HDMVCore
import SwiftData

struct ActivityInstanceRowView: View {
    @Environment(\.modelContext) private var modelContext
    @ObservedObject var settings = SettingsStore.shared
    
    let instance: ActivityInstance
    let selectedDate: Date
    
    init(
        instance: ActivityInstance,
        selectedDate: Date? = nil,
    ) {
        self.instance = instance
        self.selectedDate = selectedDate ?? instance.timeStart
    }
    
    var body: some View {
        VStack {
            basicsSection
            detailsSection
        }
        .frame(maxWidth: .infinity)
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primaryBackground)
        )
        
    }
    
    
    @ViewBuilder
    private var basicsSection: some View {
        
        let overridingOption = instance.resolvedOptionsPills.first(where: { $0.replacesActivityName })
        
        ZStack(alignment: .topTrailing) {
            
            VStack(alignment: .leading) {
                HStack() {
                    IconView(
                        iconString: overridingOption?.icon ?? instance.activity?.icon ?? "questionmark.circle",
                        size: 30,
                        tint: (instance.activity == nil || instance.activity?.isTodo == true) ? .red : .primary,
                    )
                    
                    VStack(alignment: .leading) {
                        Text(overridingOption?.label ?? instance.activity?.name ?? "Unassigned")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundStyle((instance.activity == nil || instance.activity?.isTodo == true) ? Color.red : Color.primary)
                        DateRangeDisplayView(
                            startDate: instance.timeStart,
                            endDate: instance.timeEnd,
                            selectedDate: selectedDate,
                            startTimeZone: instance.resolvedStartTimeZone(in: modelContext),
                            endTimeZone: instance.resolvedEndTimeZone(in: modelContext)
                        )
                        .font(.subheadline)
                        
        
                        
                    }
                    Spacer()
                    
                }
                
            }
            .padding(.vertical, 4)
            
            
            SyncStatusIndicator(status: instance.syncStatus)
                .padding([.top, .trailing], 0)
        }
    }
    
    @ViewBuilder
    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            
            optionsPillsView
            
            let peopleNotes = instance.decodedLogDetails?.peopleNotes
            let hasPeopleNotes = peopleNotes?.isEmpty == false
            if !instance.persons.isEmpty || hasPeopleNotes {
                HStack(spacing: 4) {
                    if !instance.persons.isEmpty {
                        Label(instance.persons.formattedNames(), systemImage: instance.persons.count > 1 ? "person.2.fill" : "person.fill")
                            .font(.headline)
                    } else {
                        Image(systemName: "person.fill")
                            .foregroundStyle(.secondary)
                    }
                    if let notes = peopleNotes, !notes.isEmpty {
                        Text(instance.persons.isEmpty ? notes : "(+ \(notes))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .italic()
                    }
                }
            }
            
            if let details = instance.details, !details.isEmpty {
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
            
            if !instance.timed {
                HStack() {
                    Image(systemName: "clock.badge.xmark")
                        .foregroundStyle(.red)
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.red)
                        .frame(maxWidth: .infinity, minHeight: 8, maxHeight: 8)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 1)
            } else if instance.percentage != 100 {
                GradientPercentageBarView(percentage: Double(instance.percentage))
                    .frame(height: 10)
            }
            
            mealContentText
            mediaContentText
            linkedPlaceView
            
            LinkedFilesPillView(instance: instance)
            
            LifeContextsDisplayView(contextRids: instance.contextRids)
            
        }
    }
    
    @ViewBuilder
    private var optionsPillsView: some View {
        let engine = DynamicOptionsLayoutEngine(instance: instance)
        let layoutView = engine.renderAll()
        
        VStack(alignment: .leading, spacing: 4) {
            layoutView
        }
    }

    @ViewBuilder
    private var mealContentText: some View {
        let foodDetails = instance.decodedLogDetails?.food
        let hasFood = foodDetails != nil
        let mustLog = instance.activity?.must(.log_food) == true
        let canLogBackfill = settings.appMode == .backfill && instance.activity?.can(.log_food) == true
        
        if hasFood || mustLog || canLogBackfill {
            let isMissingRequiredDetails = mustLog && !hasFood
            let isMissingOptionalDetails = canLogBackfill && !hasFood
            
            FoodDetailsPillView(
                foodDetails: foodDetails,
                isMissingRequiredDetails: isMissingRequiredDetails,
                isMissingOptionalDetails: isMissingOptionalDetails,
                themeColor: .yellow
            )
        }
    }
    
    @ViewBuilder
    private var mediaContentText: some View {
        let mediaList = instance.decodedLogDetails?.media
        let hasMedia = mediaList?.isEmpty == false
        let mustLog = instance.activity?.must(.log_media) == true
        let canLogBackfill = settings.appMode == .backfill && instance.activity?.can(.log_media) == true
        
        if hasMedia {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(mediaList!.indices, id: \.self) { index in
                    let mediaDetail = mediaList![index]
                    
                    DataMediaItemPillView(itemId: mediaDetail.itemId, progress: mediaDetail.progress, mediaDetails: mediaDetail)
                }
            }
            .padding(.vertical, 4)
        } else if mustLog || canLogBackfill {
            MissingDetailWarningView(
                message: "Media not logged.",
                isRequired: mustLog
            )
        }
    }
    
    @ViewBuilder
    private var linkedPlaceView: some View {
        let placeDetails = instance.decodedLogDetails?.place
        let placeId = placeDetails?.placeId
        let hasPlace = placeId != nil
        let hasOneTimePlace = placeDetails?.isOneTimePlace == true
        let mustLink = instance.activity?.must(.link_place) == true
        let canLinkBackfill = settings.appMode == .backfill && instance.activity?.can(.link_place) == true
        
        if hasPlace {
            PlaceDisplayView(
                placeRid: placeId,
                showMapPin: true
            )
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondaryBackground)
            )
        } else if hasOneTimePlace, let customName = placeDetails?.customName {
            HStack(spacing: 6) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(.orange)
                    .font(.caption)
                Text(customName)
                    .font(.subheadline)
                    .lineLimit(1)
                Spacer()
                Text("One-time")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.secondary.opacity(0.15)))
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondaryBackground)
            )
        } else if mustLink || canLinkBackfill {
            MissingDetailWarningView(
                message: "Place not linked.",
                iconName: "mappin.circle",
                isRequired: mustLink
            )
        }
    }
    
}

// MARK: - Preview

struct InstanceSection: View {
    let title: String
    let instance: ActivityInstance
    
    @Environment(\.modelContext) private var modelContext
    
    init(
        title: String,
        instance: ActivityInstance,
    ) {
        self.title = title
        self.instance = instance
    }
    
    var body: some View {
        Section(title) {
            ActivityInstanceRowView(
                instance: instance,
                selectedDate: .now
            )
        }
    }
}



struct PreviewWrapperView: View {
    @Query private var instances: [ActivityInstance]
    @Query private var activities: [Activity]
    @Query private var trips: [Trip]
    @Query private var vehicles: [Vehicle]
    @Query private var places: [Place]
    
    var body: some View {
        List {
            if let inProgress = instances.first(where: { $0.rid == 1 }) {
                InstanceSection(
                    title: "In Progress",
                    instance: inProgress
                )
            }
            if let completed = instances.first(where: { $0.rid == 2 }) {
                InstanceSection(
                    title: "Completed",
                    instance: completed,
                )
            }
            if let unassigned = instances.first(where: { $0.rid == 3 }) {
                InstanceSection(
                    title: "Unassigned",
                    instance: unassigned,
                )
            }
            if let trip = instances.first(where: { $0.rid == 4 }) {
                InstanceSection(
                    title: "Trip",
                    instance: trip,
                )
            }
            
        }
        .navigationTitle("Activity Instances")
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Activity.self, ActivityInstance.self, Trip.self, Vehicle.self, Place.self, configurations: config)
    
    NavigationStack {
        PreviewWrapperView()
    }
    .modelContainer(container)
    .onAppear {
        let context = container.mainContext
        
        
        let place1 = Place(rid: 101, name: "HQ Office", cityRid: 1)
        let place2 = Place(rid: 102, name: "Client Site A", cityRid: 2)
        let place3 = Place(rid: 103, name: "Warehouse", cityRid: 3)
        
        let vehicle1 = Vehicle(
            rid: 201,
            name: "Van-01",
            type: .car,
        )
        
        let workActivity = Activity(
            rid: 1,
            name: "Work",
            slug: "",
            icon: "shippingbox.fill"
        )
        let lunchActivity = Activity(
            rid: 2,
            name: "Lunch Break",
            slug: "",
            icon: "fork.knife"
        )
        
        let travelActivity = Activity(
            rid: 3,
            name: "Travel",
            slug: "travel",
            icon: "point.bottomleft.forward.to.point.topright.scurvepath.fill",
            allowedCapabilities: [.create_trips]
        )
        
        let inProgressInstance = ActivityInstance(
            rid: 1,
            timeStart: .now.addingTimeInterval(-3600),
            timeEnd: nil,
            percentage: 75,
            activityRid: workActivity.rid,
            syncStatus: .syncing
        )
        
        
        let completedInstance = ActivityInstance(
            rid: 2,
            timeStart: .now.addingTimeInterval(-10800),
            timeEnd: .now.addingTimeInterval(-7200),
            percentage: 100,
            activityRid: lunchActivity.rid,
            syncStatus: .synced
        )
        
        let unassignedInstance = ActivityInstance(
            rid: 3,
            timeStart: .now,
            timeEnd: nil,
            percentage: 75,
            activityRid: nil,
            syncStatus: .unsynced
        )
        
        let travelInstance = ActivityInstance(
            rid: 4,
            timeStart: .now,
            timeEnd: nil,
            percentage: 50,
            activityRid: travelActivity.rid,
            syncStatus: .unsynced
        )
        
        let completedTrip = Trip(
            rid: 301,
            timeStart: .now.addingTimeInterval(-3500),
            timeEnd: .now.addingTimeInterval(-1800),
            parentInstance: travelInstance,
            placeStart: place1,
            placeEnd: place2,
            vehicle: nil,
            syncStatus: .synced
        )
        
        let inProgressTrip = Trip(
            rid: 302,
            timeStart: .now.addingTimeInterval(-900),
            timeEnd: nil,
            parentInstance: inProgressInstance,
            placeStart: place2,
            placeEnd: nil,
            vehicle: nil,
            syncStatus: .syncing
        )
        
        
        [place1, place2, place3].forEach { context.insert($0) }
        context.insert(vehicle1)
        [
            workActivity,
            lunchActivity,
            travelActivity
        ].forEach { context.insert($0) }
        [
            inProgressInstance,
            completedInstance,
            unassignedInstance,
            travelInstance
        ].forEach { context.insert($0) }
        [completedTrip, inProgressTrip].forEach { context.insert($0) }
        
    }
}
