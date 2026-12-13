//
//  PlaceTypesPageViewModel.swift
//  HDMV
//

import Foundation
import HDMVCore
import SwiftData

@MainActor
class PlaceTypesPageViewModel: BasePageViewModel {
    
    var syncer: AnySyncer?
    var sortDescriptors: [SortDescriptor<PlaceType>] = [SortDescriptor(\.name)]
    
    @Published var items: [PlaceType] = []
    
    // MARK: Initialization
    
    override func setup(modelContext: ModelContext) {
        super.setup(modelContext: modelContext)
        self.syncer = PlaceTypeSyncer(modelContext: modelContext)
        fetchFromCache()
    }
    
    func fetchFromCache() {
        self.items = super.fetchFromCache(sortDescriptors: sortDescriptors)
    }
    
    // MARK: - Sync & Data Lifecycle
    
    func refreshFromServer() async {
        self.items = await super.refreshFromServer(syncer: syncer, sortDescriptors: sortDescriptors)
    }
    
    func uploadLocalChanges() async {
        self.items = await super.uploadLocalChanges(syncer: syncer, sortDescriptors: sortDescriptors)
    }
    
    func fetchArchivedFromServer() async {
        self.items = await super.fetchArchivedFromServer(syncer: syncer, sortDescriptors: sortDescriptors)
    }
    
    func purgeArchivedFromCache() {
        self.items = super.purgeArchivedFromCache(sortDescriptors: sortDescriptors)
    }
    
    func deleteItem(_ item: PlaceType) {
        self.items = super.deleteItem(item, sortDescriptors: sortDescriptors)
    }
    
    // MARK: - User Actions
    
    func createPlaceType() {
        if let items = super.createPlaceholderIfNeeded(
            factory: { PlaceType(syncStatus: .unsynced) },
            sortDescriptors: sortDescriptors
        ) {
            self.items = items
        }
    }
}
