//
//  PlacesPageViewModel.swift
//  HDMV
//
//  Created by Ghislain Demael on 20.06.2025.
//

import Foundation
import HDMVCore
import SwiftData

@MainActor
class PlacesPageViewModel: BasePageViewModel {
    
    private var placeSyncer: PlaceSyncer?
    
    @Published var places: [Place] = []
    @Published var filteredPlaces: [Place] = []
    
    @Published var selectedCity: City? {
        didSet {
            updateFilteredPlaces()
        }
    }
    
    // MARK: Initialization
    
    override func setup(modelContext: ModelContext) {
        self.modelContext = modelContext
        self.placeSyncer = PlaceSyncer(modelContext: modelContext)
        fetchFromCache()
    }
    
    // MARK: - Data Loading and Caching
    
    func fetchFromCache() {
        guard let context = modelContext else { return }
        
        do {
            let placeDescriptor = FetchDescriptor<Place>(sortBy: [SortDescriptor(\.name)])
            self.places = try context.fetch(placeDescriptor)
            updateFilteredPlaces()
        } catch {
            print("Failed to fetch from cache: \(error)")
        }
    }
    
    func refreshFromServer() async {
        isLoading = true
        defer { isLoading = false }
        guard let syncer = placeSyncer else {
            print("⚠️ [PlacesPageViewModel] Syncer is nil")
            return
        }
        do {
            if let city = selectedCity, let cityRid = city.rid {
                try await syncer.pullChanges(cityRid: cityRid)
            } else {
                try await syncer.pullChanges()
            }
            fetchFromCache()
        } catch {
            print("Failed to refresh data from server: \(error)")
        }
    }
    
    func fetchArchivedFromServer() async {
        await executeFetchArchived(refreshAction: refreshFromServer)
    }
    
    func purgeArchivedFromCache() {
        executePurgeArchived(type: Place.self, context: modelContext, fetchAction: fetchFromCache)
    }
    
    func uploadLocalChanges() async {
        isLoading = true
        defer { isLoading = false }
        guard let syncer = placeSyncer else {
            print("⚠️ [PlacesPageViewModel] countriesSyncer is nil")
            return
        }
        do {
            _ = try await syncer.pushChanges()
            // TODO: For cleancode, add Place update on City Sync
            fetchFromCache()
        } catch {
            print("Failed to refresh data from server: \(error)")
        }
    }
    
    private func updateFilteredPlaces() {
        if let selectedCity = selectedCity {
            self.filteredPlaces = places.filter { $0.cityRid == selectedCity.rid }
        } else {
            self.filteredPlaces = places.filter { $0.cityRid == nil }
        }
    }
    
    // MARK: - User Actions
    
    func createPlace() {
        let sortDescriptors: [SortDescriptor<Place>] = [SortDescriptor(\.name)]
        if let updatedPlaces = super.createPlaceholderIfNeeded(
            factory: {
                Place(
                    cityRid: selectedCity?.rid,
                    city: selectedCity,
                    cache: true,
                    syncStatus: .unsynced
                )
            },
            sortDescriptors: sortDescriptors
        ) {
            self.places = updatedPlaces
            updateFilteredPlaces()
        }
    }
    
    func deletePlace(_ place: Place) {
        guard let context = modelContext else { return }
        context.delete(place)
        places.removeAll { $0.id == place.id }
        updateFilteredPlaces()
        do {
            try context.save()
        } catch {
            print("Failed to delete Place: \(error)")
        }
    }
    

    
}
