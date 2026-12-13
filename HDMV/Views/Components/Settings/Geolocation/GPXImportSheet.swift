//
//  GPXImportSheet.swift
//  HDMV
//
//  Created by Ghislain Demael on 19.03.2026.
//

import SwiftUI
import HDMVCore
import SwiftData
import Supabase

enum GPXImportIntent {
    case newTrip
    case existingTrip
    case newActivity
    case existingActivity
    case newPath
    case existingPath
}

struct GPXImportSheet: View {
    let fileURL: URL
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Query(sort: \Trip.timeStart, order: .reverse)
    private var allTrips: [Trip]
    
    @Query(sort: \ActivityInstance.timeStart, order: .reverse)
    private var allActivities: [ActivityInstance]
    
    @Query(sort: \Path.name)
    private var allPaths: [Path]
    
    @State private var parsedData: ParsedGPXData?
    @State private var isImporting = false
    @State private var isSyncingMatches = false
    @State private var errorMessage: String?
    
    @State private var intent: GPXImportIntent = .newTrip
    @State private var hasUserChangedIntent = false
    
    @State private var newPathName: String = "Imported Route"
    @State private var selectedTrip: Trip?
    @State private var selectedActivity: ActivityInstance?
    @State private var selectedPath: Path?
    
    private var fileFormatLabel: String {
        fileURL.pathExtension.lowercased() == "fit" ? "FIT" : "GPX"
    }
    
    var body: some View {
        NavigationStack {
            List {
                headerSection
                
                if let data = parsedData {
                    metricsSection(data: data)
                    intentPickerSection
                    intentDetailsSection
                } else if let error = errorMessage {
                    Text(error)
                        .foregroundStyle(.red)
                } else {
                    ProgressView("Analyzing \(fileFormatLabel)...")
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .listStyle(.insetGrouped)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { VaultImportService.shared.cleanupFile() }
                        .disabled(isImporting)
                }
            }
            .safeAreaInset(edge: .bottom) {
                importButton
            }
            .onAppear {
                parseFile()
            }
        }
    }
    
    // MARK: - View Components
    
    @ViewBuilder
    private var headerSection: some View {
        Section {
            VStack(spacing: 12) {
                Image(systemName: "map.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.blue)
                
                Text("\(fileFormatLabel) Route Found")
                    .font(.title2).bold()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
        }
        .listRowBackground(Color.clear)
    }
    
    @ViewBuilder
    private func metricsSection(data: ParsedGPXData) -> some View {
        Section("Route Data") {
            metricRow(title: "Distance", value: "\(String(format: "%.2f", data.metrics.distance / 1000)) km")
            metricRow(title: "Elevation Gain", value: "\(String(format: "%.0f", data.metrics.elevationGain)) m")
            metricRow(title: "Recorded", value: data.timeStart.formatted(date: .abbreviated, time: .shortened))
        }
    }
    
    @ViewBuilder
    private var intentPickerSection: some View {
        Section("Action") {
            Picker("Import As", selection: $intent) {
                Text("New Trip").tag(GPXImportIntent.newTrip)
                Text("Update Trip").tag(GPXImportIntent.existingTrip)
                Text("New Activity").tag(GPXImportIntent.newActivity)
                Text("Update Activity").tag(GPXImportIntent.existingActivity)
                Text("New Path").tag(GPXImportIntent.newPath)
                Text("Update Path").tag(GPXImportIntent.existingPath)
            }
            .pickerStyle(.menu)
            .onChange(of: intent) { _, _ in
                hasUserChangedIntent = true
            }
        }
    }
    
    @ViewBuilder
    private var intentDetailsSection: some View {
        Section {
            switch intent {
                case .newTrip:
                    Text("This will log a brand new completed Trip based on the timestamps in the GPX file.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                case .existingTrip:
                    if isSyncingMatches && matchingTrips.isEmpty {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Loading trips around GPX date...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if matchingTrips.isEmpty {
                        Text("No trips found on this day (±3h).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("Select Trip", selection: $selectedTrip) {
                            Text("Select a Trip...").tag(Trip?.none)
                            ForEach(matchingTrips) { trip in
                                Text(tripLabel(for: trip)).tag(Trip?.some(trip))
                            }
                        }
                    }
                    if selectedTrip != nil {
                        Text("Warning: This will overwrite the selected Trip's GPS data and attach this file to it.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                case .newActivity:
                    Text("This will log a brand new completed Activity based on the timestamps in the GPX file.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                case .existingActivity:
                    if isSyncingMatches && matchingActivities.isEmpty {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Loading activities around GPX date...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else if matchingActivities.isEmpty {
                        Text("No activities found on this day (±3h).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("Select Activity", selection: $selectedActivity) {
                            Text("Select an Activity...").tag(ActivityInstance?.none)
                            ForEach(matchingActivities) { activity in
                                Text("\(activity.activity?.name ?? "Activity") - \(activity.timeStart.formatted(date: .abbreviated, time: .shortened))")
                                    .tag(ActivityInstance?.some(activity))
                            }
                        }
                    }
                    if selectedActivity != nil {
                        Text("This will attach this GPX file to the selected Activity.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                case .newPath:
                    TextField("Path Name", text: $newPathName)
                    
                case .existingPath:
                    Picker("Select Path", selection: $selectedPath) {
                        Text("Select a Path...").tag(Path?.none)
                        ForEach(allPaths) { path in
                            Text(path.name).tag(Path?.some(path))
                        }
                    }
                    if selectedPath != nil {
                        Text("Warning: This will overwrite the selected Path's route map and attach this file to it.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
            }
        }
    }
    
    @ViewBuilder
    private var importButton: some View {
        Button(action: {
            Task { await processImport() }
        }) {
            if isImporting {
                ProgressView().tint(.white)
            } else {
                Text(buttonText)
                    .bold()
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(isImportDisabled ? Color.gray : Color.blue)
        .foregroundColor(.white)
        .cornerRadius(12)
        .padding(.horizontal)
        .padding(.bottom)
        .disabled(isImportDisabled)
    }
    
    // MARK: - Helpers
    
    /// Day(s) of the GPX recording padded by 3 hours before start-of-day and 3 hours after end-of-day.
    private var gpxDateWindow: (start: Date, end: Date)? {
        guard let data = parsedData else { return nil }
        let calendar = Calendar.current
        let startDay = calendar.startOfDay(for: data.timeStart)
        let endDayStart = calendar.startOfDay(for: max(data.timeStart, data.timeEnd))
        guard let endDayNext = calendar.date(byAdding: .day, value: 1, to: endDayStart) else {
            return nil
        }
        let buffer: TimeInterval = 3 * 3600
        return (
            start: startDay.addingTimeInterval(-buffer),
            end: endDayNext.addingTimeInterval(buffer)
        )
    }
    
    private var matchingTrips: [Trip] {
        guard let window = gpxDateWindow else { return [] }
        return allTrips
            .filter { trip in
                let tripEnd = trip.timeEnd ?? trip.timeStart
                return trip.timeStart < window.end && tripEnd >= window.start
            }
            .sorted { $0.timeStart < $1.timeStart }
    }
    
    private var matchingActivities: [ActivityInstance] {
        guard let window = gpxDateWindow else { return [] }
        return allActivities
            .filter { activity in
                let activityEnd = activity.timeEnd ?? activity.timeStart
                return activity.timeStart < window.end && activityEnd >= window.start
            }
            .sorted { $0.timeStart < $1.timeStart }
    }
    
    private func tripLabel(for trip: Trip) -> String {
        let timeStr = trip.timeStart.formatted(date: .abbreviated, time: .shortened)
        let gpxBadge = trip.geojsonTrack != nil ? " [GPX]" : ""
        if let startName = trip.placeStart?.name, let endName = trip.placeEnd?.name {
            return "\(timeStr) • \(startName) → \(endName)\(gpxBadge)"
        } else if let startName = trip.placeStart?.name {
            return "\(timeStr) • \(startName)\(gpxBadge)"
        }
        return "\(timeStr)\(gpxBadge)"
    }
    
    private var buttonText: String {
        switch intent {
            case .newTrip: return "Log Trip & Vault File"
            case .existingTrip: return "Update Trip & Vault File"
            case .newActivity: return "Log Activity & Vault File"
            case .existingActivity: return "Update Activity & Vault File"
            case .newPath: return "Save Path & Vault File"
            case .existingPath: return "Update Path & Vault File"
        }
    }
    
    private var isImportDisabled: Bool {
        if parsedData == nil || isImporting { return true }
        if intent == .existingTrip && selectedTrip == nil { return true }
        if intent == .existingActivity && selectedActivity == nil { return true }
        if intent == .existingPath && selectedPath == nil { return true }
        return false
    }
    
    private func metricRow(title: String, value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).bold()
        }
    }
    
    private func parseFile() {
        let isFit = fileURL.pathExtension.lowercased() == "fit"
        let parsed = isFit
            ? FITParserService.shared.parse(url: fileURL)
            : GPXParserService.shared.parse(url: fileURL)
        
        if let data = parsed {
            self.parsedData = data
            self.newPathName = "Route: " + data.timeStart.formatted(date: .abbreviated, time: .omitted)
            
            selectClosestMatches(for: data)
            
            Task {
                await syncLogsForGPXWindow(data: data)
            }
        } else {
            self.errorMessage = "Could not parse this \(fileFormatLabel) file."
        }
    }
    
    private func selectClosestMatches(for data: ParsedGPXData) {
        if selectedTrip == nil {
            selectedTrip = matchingTrips.min(by: {
                abs($0.timeStart.timeIntervalSince(data.timeStart)) < abs($1.timeStart.timeIntervalSince(data.timeStart))
            })
        }
        if !hasUserChangedIntent,
           let closest = selectedTrip,
           abs(closest.timeStart.timeIntervalSince(data.timeStart)) <= 30 * 60 {
            intent = .existingTrip
        }
        if selectedActivity == nil {
            selectedActivity = matchingActivities.min(by: {
                abs($0.timeStart.timeIntervalSince(data.timeStart)) < abs($1.timeStart.timeIntervalSince(data.timeStart))
            })
        }
    }
    
    @MainActor
    private func syncLogsForGPXWindow(data: ParsedGPXData) async {
        guard let window = gpxDateWindow else { return }
        isSyncingMatches = true
        defer { isSyncingMatches = false }
        
        let calendar = Calendar.current
        var dayCursor = calendar.startOfDay(for: window.start)
        let lastDay = calendar.startOfDay(for: window.end)
        
        var daysToPull: [Date] = []
        while dayCursor <= lastDay {
            daysToPull.append(dayCursor)
            guard let next = calendar.date(byAdding: .day, value: 1, to: dayCursor) else { break }
            dayCursor = next
        }
        
        let tripSyncer = TripSyncer(modelContext: modelContext)
        let activitySyncer = ActivityInstanceSyncer(modelContext: modelContext)
        
        for day in daysToPull {
            do {
                try await tripSyncer.pullChanges(date: day)
            } catch {
                print("⚠️ GPXImportSheet: Failed to pull trips for \(day): \(error)")
            }
            do {
                try await activitySyncer.pullChanges(date: day)
            } catch {
                print("⚠️ GPXImportSheet: Failed to pull activities for \(day): \(error)")
            }
        }
        
        selectClosestMatches(for: data)
    }
    
    // MARK: - Import Routing logic
    
    @MainActor
    private func processImport() async {
        guard let data = parsedData else { return }
        isImporting = true
        defer { isImporting = false }
        
        do {
            let vaultPath = try await uploadToVault(startDate: data.timeStart)
            
            switch intent {
                case .newTrip:
                    let newTrip = Trip(timeStart: data.timeStart, timeEnd: data.timeEnd)
                    newTrip.pathMetrics = data.metrics
                    newTrip.geojsonTrack = data.geojsonCoordinates
                    if let path = vaultPath {
                        newTrip.linkedFilePaths = [path]
                    }
                    modelContext.insert(newTrip)
                    
                case .existingTrip:
                    guard let trip = selectedTrip else { return }
                    trip.pathMetrics = data.metrics
                    trip.geojsonTrack = data.geojsonCoordinates
                    if let path = vaultPath, !trip.linkedFilePaths.contains(path) {
                        trip.linkedFilePaths.append(path)
                    }
                    trip.markAsModified()

                case .newActivity:
                    let newActivity = ActivityInstance(
                        timeStart: data.timeStart,
                        timeEnd: data.timeEnd,
                        linkedFilePaths: vaultPath.map { [$0] } ?? []
                    )
                    if let todoActivity = ActivityInstance.fetchTodoActivity(in: modelContext) {
                        newActivity.activity = todoActivity
                        newActivity.activityRid = todoActivity.rid
                    }
                    modelContext.insert(newActivity)

                case .existingActivity:
                    guard let activity = selectedActivity else { return }
                    if let path = vaultPath, !activity.linkedFilePaths.contains(path) {
                        activity.linkedFilePaths.append(path)
                    }
                    activity.markAsModified()
                    
                case .newPath:
                    let newPath = Path(name: newPathName, metrics: data.metrics, geojsonTrack: data.geojsonCoordinates)
                    newPath.gpxFilePath = vaultPath
                    modelContext.insert(newPath)
                    
                case .existingPath:
                    guard let path = selectedPath else { return }
                    path.metrics = data.metrics
                    path.geojsonTrack = data.geojsonCoordinates
                    path.gpxFilePath = vaultPath
                    path.markAsModified() // Assuming Path has this sync flag
            }
            
            try modelContext.save()
            VaultImportService.shared.cleanupFile()
            
        } catch {
            self.errorMessage = "Failed to upload: \(error.localizedDescription)"
        }
    }
    
    private func uploadToVault(startDate: Date) async throws -> String? {
        guard let client = SupabaseService.shared.client else { return nil }
        let fileData = try Data(contentsOf: fileURL)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy/MM/yyyy-MM-dd_HH-mm"
        let datePrefix = formatter.string(from: startDate)
        
        let recordId: String
        let recordType: String
        
        switch intent {
            case .existingTrip:
                recordId = selectedTrip?.rid.map { String($0) } ?? UUID().uuidString.prefix(8).description
                recordType = "trip"
            case .existingActivity:
                recordId = selectedActivity?.rid.map { String($0) } ?? UUID().uuidString.prefix(8).description
                recordType = "activity"
            case .existingPath:
                recordId = selectedPath?.rid.map { String($0) } ?? UUID().uuidString.prefix(8).description
                recordType = "path"
            case .newActivity:
                recordId = UUID().uuidString.prefix(8).description
                recordType = "activity"
            default:
                recordId = UUID().uuidString.prefix(8).description
                recordType = intent == .newTrip ? "trip" : "path"
        }
        
        let ext = fileURL.pathExtension.lowercased().isEmpty ? "gpx" : fileURL.pathExtension.lowercased()
        let storagePath = "linked_files/\(datePrefix)_\(recordType)_\(recordId).\(ext)"
        
        try await client.storage.from("vault").upload(
            storagePath,
            data: fileData,
            options: FileOptions(contentType: "application/octet-stream", upsert: true)
        )
        return storagePath
    }
}
