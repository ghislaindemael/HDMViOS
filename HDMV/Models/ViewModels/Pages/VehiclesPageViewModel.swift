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
class VehiclesPageViewModel: BasePageViewModel {
    
    private var vehicleSyncer: VehicleSyncer?
    
    @Published var vehicles: [Vehicle] = []
    @Published var filteredVehicles: [Vehicle] = []
    @Published var selectedType: VehicleType? = .car
    
    // MARK: Initialization
    
    override func setup(modelContext: ModelContext) {
        self.modelContext = modelContext
        self.vehicleSyncer = VehicleSyncer(modelContext: modelContext)
        fetchFromCache()
    }
    
    // MARK: - Data Loading and Caching
    
    func fetchFromCache() {
        guard let context = modelContext else { return }
        
        do {
            let descriptor = FetchDescriptor<Vehicle>(sortBy: [SortDescriptor(\.name)])
            self.vehicles = try context.fetch(descriptor)
            self.refreshFilteredVehicles()
        } catch {
            print("Failed to fetch from cache: \(error)")
        }
    }
    
    func refreshFromServer() async {
        isLoading = true
        defer { isLoading = false }
        guard let syncer = vehicleSyncer else {
            print("⚠️ [VehiclesPageViewModel] Syncer is nil")
            return
        }
        do {
            try await syncer.pullChanges()
            fetchFromCache()
        } catch {
            print("Failed to refresh data from server: \(error)")
        }
    }
    
    func fetchArchivedFromServer() async {
        await executeFetchArchived(refreshAction: refreshFromServer)
    }
    
    func purgeArchivedFromCache() {
        executePurgeArchived(type: Vehicle.self, context: modelContext, fetchAction: fetchFromCache)
    }
    
    func uploadLocalChanges() async {
        isLoading = true
        defer { isLoading = false }
        guard let syncer = vehicleSyncer else {
            print("⚠️ [VehiclesPageViewModel] countriesSyncer is nil")
            return
        }
        do {
            _ = try await syncer.pushChanges()
            // TODO: For cleancode, add Trip update on Vehicle Sync
            fetchFromCache()
        } catch {
            print("Failed to refresh data from server: \(error)")
        }
    }
    
    func refreshFilteredVehicles() {
        if let selectedType = selectedType {
            self.filteredVehicles = vehicles.filter { $0.type == selectedType }
        } else {
            self.filteredVehicles = vehicles
        }
    }
    
    // MARK: - User Actions
    
    func createVehicle() {
        let sortDescriptors: [SortDescriptor<Vehicle>] = [SortDescriptor(\.name)]
        if let updatedVehicles = super.createPlaceholderIfNeeded(
            factory: {
                Vehicle(
                    type: selectedType ?? .unset,
                    cache: true,
                    syncStatus: .unsynced
                )
            },
            sortDescriptors: sortDescriptors
        ) {
            self.vehicles = updatedVehicles
            refreshFilteredVehicles()
        }
    }
    
    func deleteVehicle(_ vehicle: Vehicle) {
        guard let context = modelContext else { return }
        context.delete(vehicle)
        vehicles.removeAll { $0.id == vehicle.id }
        refreshFilteredVehicles()
        do {
            try context.save()
        } catch {
            print("Failed to delete Vehicle: \(error)")
        }
    }
    

    
}
