//
//  PlaceSelectorView.swift
//  HDMV
//
//  Created by Ghislain Demael on 24.09.2025.
//


import SwiftUI
import HDMVCore
import SwiftData

struct PlaceSelectorView: View {
    @Environment(\.modelContext) private var modelContext
    
    @Binding var selectedPlace: Place?
    var linkedPlaceRid: Int?
    var selectedVehicle: Vehicle?
    var selectedActivity: Activity?
    var targetDate: Date?
    var disableSuggestion: Bool
    var isForTrip: Bool
    
    @State private var displayCityId: Int?
    @State private var initialPlace: Place?
    @State private var uncachedPlaceholder: Place?
    @State private var uncachedCity: City?
    
    @State private var suggestedPlace: Place?
    @State private var showSuggestion: Bool = true
    @State private var isShowingPlacesSheet: Bool = false
    @State private var isShowingCitiesSheet: Bool = false
    
    // MARK: - Init
    
    init(
        selectedPlace: Binding<Place?>,
        linkedPlaceRid: Int? = nil,
        selectedVehicle: Vehicle? = nil,
        selectedActivity: Activity? = nil,
        targetDate: Date? = nil,
        disableSuggestion: Bool = false,
        isForTrip: Bool = false
    ) {
        self._selectedPlace = selectedPlace
        self.linkedPlaceRid = linkedPlaceRid
        self.selectedVehicle = selectedVehicle
        self.selectedActivity = selectedActivity
        self.targetDate = targetDate
        self.disableSuggestion = disableSuggestion
        self.isForTrip = isForTrip
    }
    
    private func initializeState() {
        if let savedPlace = selectedPlace {
            self.initialPlace = savedPlace
            self.displayCityId = savedPlace.cityRid
            self.checkUncachedCity(cityRid: savedPlace.cityRid)
        } else if let rid = linkedPlaceRid {
            if let fetched = fetchPlace(withId: rid) {
                self.selectedPlace = fetched
                self.displayCityId = fetched.cityRid
                self.checkUncachedCity(cityRid: fetched.cityRid)
            } else {
                self.uncachedPlaceholder = Place(rid: rid, name: "Uncached Place")
            }
        }
    }
    
    // MARK: - Data Queries
    @Query(FetchDescriptor<City>(
        predicate: #Predicate { $0.cache == true },
        sortBy: [SortDescriptor(\.name)]))
    private var cities: [City]
    
    @Query(FetchDescriptor<Place>(
        predicate: #Predicate { $0.cache == true },
        sortBy: [SortDescriptor(\.name)]))
    private var cachedPlaces: [Place]
    
    @Query(FetchDescriptor<TransitLine>())
    private var transitLines: [TransitLine]
    
    private var placesForSelectedCity: [Place] {
        guard let cityId = displayCityId else { return [] }
        let allPlacesInCity = cachedPlaces.filter { $0.cityRid == cityId }
        return filterPlaces(allPlacesInCity)
    }
    
    private func isPlaceAllowedForVehicle(_ place: Place, vehicle: Vehicle) -> Bool {
        // Rule 1: Transit Line
        if let vRid = vehicle.rid {
            let matchingTransitLines = transitLines.filter { $0.allowedVehicleRids?.contains(vRid) == true }
            if !matchingTransitLines.isEmpty {
                let allowedPlaceRids = matchingTransitLines.flatMap { $0.stops ?? [] }
                    .compactMap { $0.station?.placeRid }
                if let placeRid = place.rid, allowedPlaceRids.contains(placeRid) {
                    return true
                }
            }
        }
        
        // Rule 2, 3, 4: Generic Filtering
        let emptyIds = place.allowedVehicleRids.isEmpty
        let emptySlugs = place.allowedVehicleTypeSlugs.isEmpty
        
        // Rule 2: Both empty
        if emptyIds && emptySlugs { return true }
        
        // Rule 3: Specific ID
        if let vRid = vehicle.rid, place.allowedVehicleRids.contains(vRid) {
            return true
        }
        
        // Rule 4: Broad Type
        if place.allowedVehicleTypeSlugs.contains(vehicle.typeSlug) {
            return true
        }
        
        return false
    }
    
    private func filterPlaces(_ places: [Place]) -> [Place] {
        // Option check
        let filteredByOptions = places.filter { place in
            if isForTrip {
                if let options = place.decodedOptions, let reachable = options.reachableInTrip, reachable == false {
                    return false
                }
            }
            return true
        }
        
        return filteredByOptions.filter { place in
            if let vehicle = selectedVehicle, !isPlaceAllowedForVehicle(place, vehicle: vehicle) {
                return false
            }
            if let activity = selectedActivity, !activity.allowsPlace(place) {
                return false
            }
            return true
        }
    }

    
    // MARK: - Body
    var body: some View {
        VStack(alignment: .leading) {
            if let uncached = uncachedPlaceholder {
                HStack {
                    Text("Uncached place:")
                    Spacer()
                    Text("Rid: #\(uncached.rid ?? -1)")
                        .foregroundStyle(.orange)
                        .bold()
                }
                Divider()
            }
            
            cityPicker
            
            if displayCityId != nil {
                placePicker
                    .padding(.top, 2)
            }
            
            if showSuggestion, let suggestion = suggestedPlace, suggestion.rid != selectedPlace?.rid {
                Divider()
                Button {
                    withAnimation {
                        displayCityId = suggestion.cityRid
                        selectedPlace = suggestion
                        showSuggestion = false
                    }
                } label: {
                    Label("\(suggestion.name)", systemImage: "sparkles")
                        .lineLimit(1)
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.borderless)
                .padding(.top, 4)
            }
        }
        .sheet(isPresented: $isShowingPlacesSheet, onDismiss: {
            computeSuggestedPlace()
        }) {
            PlacesPage(
                initialCity: cities.first(where: { $0.rid == displayCityId }) ?? uncachedCity,
                isSheet: true
            )
        }
        .sheet(isPresented: $isShowingCitiesSheet) {
            CitiesPage(isSheet: true)
        }
        .onAppear {
            initializeState()
            computeSuggestedPlace()
        }
        .onChange(of: selectedVehicle?.persistentModelID) { _, _ in
            showSuggestion = true
            computeSuggestedPlace()
        }
        .onChange(of: selectedActivity?.persistentModelID) { _, _ in
            showSuggestion = true
            computeSuggestedPlace()
        }
        .onChange(of: targetDate) { _, _ in
            computeSuggestedPlace()
        }
    }
    
    // MARK: - Subviews
    private var uncachedPlaceView: some View {
        HStack {
            Text("Selected")
            Spacer()
            Text("Uncached")
                .bold()
                .foregroundStyle(.orange)
        }
    }
    
    private var selectedCityLabel: String {
        guard let cityId = displayCityId else {
            return "Select a City"
        }
        if let city = cities.first(where: { $0.rid == cityId }) {
            return city.name
        }
        if let uncached = uncachedCity, uncached.rid == cityId {
            return "\(uncached.name) (Uncached)"
        }
        return "Select a City"
    }
    
    private var cityPicker: some View {
        LabeledContent("City") {
            Menu {
                Picker("City", selection: $displayCityId) {
                    Text("Select a City").tag(nil as Int?)
                    
                    if let uncached = uncachedCity, !cities.contains(where: { $0.rid == uncached.rid }) {
                        Text("\(uncached.name) (Uncached)").tag(uncached.rid as Int?)
                    }
                    
                    ForEach(cities) { city in
                        Text(city.name).tag(city.rid as Int?)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                
                Divider()
                Button {
                    isShowingCitiesSheet = true
                } label: {
                    Label("Show all cities", systemImage: "list.bullet")
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectedCityLabel)
                        .lineLimit(1)
                        .id(selectedCityLabel)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .foregroundStyle(.primary)
                .transaction { $0.animation = nil }
            }
        }
        .onChange(of: displayCityId) { oldId, newId in
            if oldId != nil && oldId != newId {
                selectedPlace = nil
            }
        }
    }
    
    private var selectedPlaceLabel: String {
        guard let selected = selectedPlace, selected.cityRid == displayCityId else {
            return "Select a Place"
        }
        if !placesForSelectedCity.contains(where: { $0.id == selected.id }) {
            return selected.cache ? selected.name : "\(selected.name) (Uncached)"
        }
        return selected.name
    }
    
    private var placePicker: some View {
        LabeledContent("Place") {
            Menu {
                Picker("Place", selection: $selectedPlace) {
                    Text("Select a Place").tag(nil as Place?)
                    
                    if let selected = selectedPlace, !placesForSelectedCity.contains(where: { $0.id == selected.id }) {
                        if selected.cityRid == displayCityId {
                            Text(selected.cache ? selected.name : "\(selected.name) (Uncached)").tag(selected as Place?)
                        }
                    }
                    
                    let favorites = placesForSelectedCity.filter { $0.isFavorite }
                    let others = placesForSelectedCity.filter { !$0.isFavorite }
                    
                    if !favorites.isEmpty {
                        ForEach(favorites) { place in
                            Text(place.name).tag(place as Place?)
                        }
                        Divider()
                    }
                    
                    ForEach(others) { place in
                        Text(place.name).tag(place as Place?)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                
                Divider()
                Button {
                    isShowingPlacesSheet = true
                } label: {
                    Label("Show all places", systemImage: "list.bullet")
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectedPlaceLabel)
                        .lineLimit(1)
                        .id(selectedPlaceLabel)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .foregroundStyle(.primary)
                .transaction { $0.animation = nil }
            }
        }
        .onChange(of: selectedPlace) { _, newPlace in
            self.initialPlace = selectedPlace
        }
    }

    // MARK: - Logic
    private func fetchPlace(withId id: Int?) -> Place? {
        guard let placeId = id else { return nil }
        let predicate = #Predicate<Place> { $0.rid == placeId }
        var descriptor = FetchDescriptor(predicate: predicate)
        descriptor.fetchLimit = 1
        return try? modelContext.fetch(descriptor).first
    }
    
    private func checkUncachedCity(cityRid: Int?) {
        guard let cityRid = cityRid else { return }
        if !cities.contains(where: { $0.rid == cityRid }) {
            self.uncachedCity = fetchCity(withId: cityRid)
        }
    }
    
    private func fetchCity(withId id: Int?) -> City? {
        guard let cityId = id else { return nil }
        let predicate = #Predicate<City> { $0.rid == cityId }
        var descriptor = FetchDescriptor(predicate: predicate)
        descriptor.fetchLimit = 1
        return try? modelContext.fetch(descriptor).first
    }
    
    private func isValidSuggestion(_ place: Place) -> Bool {
        if place.isVirtual {
            return false
        }
        if isForTrip && place.decodedOptions?.reachableInTrip == false {
            return false
        }
        if let vehicle = selectedVehicle, !isPlaceAllowedForVehicle(place, vehicle: vehicle) {
            return false
        }
        if let activity = selectedActivity, !activity.allowsPlace(place) {
            return false
        }
        return true
    }
    
    private func computeSuggestedPlace() {
        guard !disableSuggestion else {
            self.suggestedPlace = nil
            return
        }
        
        let date = targetDate ?? .now
        
        // 1. Fetch latest Trip end place
        let tripsPredicate = #Predicate<Trip> { $0.timeStart <= date }
        var tripsDescriptor = FetchDescriptor(predicate: tripsPredicate, sortBy: [SortDescriptor(\.timeStart, order: .reverse)])
        tripsDescriptor.fetchLimit = 100
        let recentTrips = (try? modelContext.fetch(tripsDescriptor)) ?? []
        
        var latestTrip: Trip? = nil
        var latestTripPlace: Place? = nil
        for trip in recentTrips {
            guard let end = trip.timeEnd, end <= date, let placeId = trip.placeEndRid else { continue }
            if let place = trip.placeEnd ?? fetchPlace(withId: placeId), isValidSuggestion(place) {
                latestTrip = trip
                latestTripPlace = place
                break
            }
        }
        
        // Fallback: if a specific vehicle is selected and no valid trip was in the recent window,
        // look up the latest trip taken with that vehicle.
        if latestTrip == nil, let vRid = selectedVehicle?.rid {
            let vehicleTripsPredicate = #Predicate<Trip> { $0.timeStart <= date && $0.vehicleRid == vRid }
            var vehicleTripsDescriptor = FetchDescriptor(
                predicate: vehicleTripsPredicate,
                sortBy: [SortDescriptor(\.timeStart, order: .reverse)]
            )
            vehicleTripsDescriptor.fetchLimit = 20
            let vehicleTrips = (try? modelContext.fetch(vehicleTripsDescriptor)) ?? []
            for trip in vehicleTrips {
                guard let end = trip.timeEnd, end <= date, let placeId = trip.placeEndRid else { continue }
                if let place = trip.placeEnd ?? fetchPlace(withId: placeId), isValidSuggestion(place) {
                    latestTrip = trip
                    latestTripPlace = place
                    break
                }
            }
        }
        
        // 2. Fetch latest Activity with a Place
        let activitiesPredicate = #Predicate<ActivityInstance> { $0.timeStart <= date }
        var activitiesDescriptor = FetchDescriptor(predicate: activitiesPredicate, sortBy: [SortDescriptor(\.timeStart, order: .reverse)])
        activitiesDescriptor.fetchLimit = 100
        let recentActivities = (try? modelContext.fetch(activitiesDescriptor)) ?? []
        
        var latestActivityWithPlace: ActivityInstance? = nil
        var latestActivityPlace: Place? = nil
        for activity in recentActivities {
            guard let placeId = activity.decodedLogDetails?.place?.placeId else { continue }
            if let place = fetchPlace(withId: placeId), isValidSuggestion(place) {
                latestActivityWithPlace = activity
                latestActivityPlace = place
                break
            }
        }
        
        let tripTime = latestTrip?.timeEnd ?? .distantPast
        let activityTime = latestActivityWithPlace?.timeStart ?? .distantPast
        
        if tripTime == .distantPast && activityTime == .distantPast {
            self.suggestedPlace = nil
            return
        }
        
        if activityTime >= tripTime {
            self.suggestedPlace = latestActivityPlace
        } else {
            self.suggestedPlace = latestTripPlace
        }
    }
    
}
