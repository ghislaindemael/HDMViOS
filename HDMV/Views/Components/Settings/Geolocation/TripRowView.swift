//
//  TripRowView.swift
//  HDMV
//
//  Created by Ghislain Demael on 22.06.2025.
//


import SwiftUI
import HDMVCore
import SwiftData

struct TripRowView: View {
    @Environment(\.modelContext) private var modelContext
    let trip: Trip
    let selectedDate: Date?
    let onEnd: (() -> Void)?
    
    @Query private var tripOptionMappings: [DataLogOptionMapping]

    init(trip: Trip, selectedDate: Date? = nil, onEnd: (() -> Void)? = nil) {
        self.trip = trip
        self.selectedDate = selectedDate
        self.onEnd = onEnd
        
        let vId = trip.vehicleRid ?? -1
        let vSlug = trip.vehicle?.typeSlug ?? "unset"
        _tripOptionMappings = Query(filter: #Predicate<DataLogOptionMapping> { 
            $0.vehicleRid == vId || $0.vehicleTypeSlug == vSlug 
        }, sort: \DataLogOptionMapping.priority)
    }
    
    
    var body: some View {
        VStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    VehicleDisplayView(trip: trip)
                    
                    if trip.amDriver {
                        Image(systemName: "steeringwheel")
                            .foregroundColor(.secondary)
                            .imageScale(.small)
                    }
                    
                    Spacer()
                    SyncStatusIndicator(status: trip.syncStatus)
                }
                
                DateRangeDisplayView(
                    startDate: trip.timeStart,
                    endDate: trip.timeEnd,
                    selectedDate: selectedDate ?? trip.timeStart,
                    startTimeZone: trip.resolvedStartTimeZone(in: modelContext),
                    endTimeZone: trip.resolvedEndTimeZone(in: modelContext)
                )
                PlaceDisplayView(placeRid: trip.placeStartRid)
                HStack {
                    Image(systemName: "arrow.turn.down.right")
                    PlaceDisplayView(placeRid: trip.placeEndRid)
                }
                
                let metrics = trip.pathMetrics ?? trip.path?.metrics
                if trip.transitLine != nil || trip.path != nil || metrics != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        if let transitLine = trip.transitLine {
                            HStack(spacing: 4) {
                                Image(systemName: "tram.fill")
                                Text(transitLine.name)
                            }
                            .fontWeight(.semibold)

                        } else if let path = trip.path {
                            HStack(spacing: 4) {
                                Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                                Text(path.name)
                            }
                            .fontWeight(.semibold)

                        }
                        
                        if let metrics = metrics {
                            PathMetricsRowView(
                                metrics: metrics,
                                showTitle: false,
                                bubble: false
                            )
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.blue.opacity(0.15))
                    .foregroundColor(.blue)
                    .cornerRadius(8)
                }
                
                let engine = DynamicOptionsLayoutEngine(
                    mappings: tripOptionMappings,
                    decodedOptions: trip.decodedLogDetails?.options,
                    modelContext: trip.modelContext
                )
                engine.renderAll()
                
                let peopleNotes = trip.decodedLogDetails?.peopleNotes
                let hasPeopleNotes = peopleNotes?.isEmpty == false
                if !trip.persons.isEmpty || hasPeopleNotes {
                    HStack(spacing: 4) {
                        if !trip.persons.isEmpty {
                            Label(trip.persons.formattedNames(), systemImage: trip.persons.count > 1 ? "person.2.fill" : "person.fill")
                                .font(.headline)
                        } else {
                            Image(systemName: "person.fill")
                                .foregroundStyle(.secondary)
                        }
                        if let notes = peopleNotes, !notes.isEmpty {
                            Text(trip.persons.isEmpty ? notes : "(+ \(notes))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .italic()
                        }
                    }
                }
                
                if let details = trip.details, !details.isEmpty {
                    Text(details)
                }
                
                LinkedFilesPillView(trip: trip)
                
                LifeContextsDisplayView(contextRids: trip.contextRids)
                
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            if trip.timeEnd == nil, let onEnd = onEnd {
                EndItemButton(title: "End Trip") {
                    onEnd()
                }
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primaryBackground)
        )
    }
    
}


