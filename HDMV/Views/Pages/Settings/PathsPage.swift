//
//  PathsPage.swift
//  HDMV
//
//  Created by Ghislain Demael on 31.07.2025.
//

import SwiftUI
import HDMVCore
import SwiftData

struct PathsPage: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var viewModel = PathsPageViewModel()
    
    @Query(sort: \Path.name) private var paths: [Path]
    
    @Query(sort: \City.name) private var cities: [City]
    @Query private var places: [Place]
    
    @State private var pathToEdit: Path?
    @State private var selectedCity: City? = nil
    @State private var searchText: String = ""
    
    private var hasLocalChanges: Bool {
        return paths.contains(where: { $0.syncStatus != .synced })
    }
    
    private var cityFilteredPaths: [Path] {
        guard let selectedCity = selectedCity else {
            return paths
        }
        
        let placeRidSet = Set(places
            .filter { $0.cityRid == selectedCity.rid }
            .compactMap { $0.rid })
        
        return paths.filter { path in
            let hasStart = path.placeStartRids.contains { placeRidSet.contains($0) }
            let hasEnd = path.placeEndRids.contains { placeRidSet.contains($0) }
            return hasStart || hasEnd
        }
    }
    
    private var searchQuery: CatalogueSearchQuery {
        CatalogueSearchQuery(searchText)
    }
    
    private var unsetPaths: [Path] {
        paths.filter { $0.name.isUnset() }
    }
    
    private var validPaths: [Path] {
        if searchQuery.isActive {
            let matchingPlaceRids = Set(
                searchQuery.text.isEmpty ? [] :
                places
                    .filter { $0.name.localizedCaseInsensitiveContains(searchQuery.text) }
                    .compactMap { $0.rid }
            )
            return paths.filter { path in
                path.name.isNotUnset() && searchQuery.matches(cache: path.cache) { query in
                    path.name.localizedCaseInsensitiveContains(query) ||
                    path.placeStartRids.contains { matchingPlaceRids.contains($0) } ||
                    path.placeEndRids.contains { matchingPlaceRids.contains($0) }
                }
            }
        }
        return cityFilteredPaths.filter { $0.name.isNotUnset() }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                if !searchQuery.isActive {
                    cityFilterPicker
                }
                pathsList
            }
            .navigationTitle("Paths")
            .catalogueSearchable(text: $searchText, prompt: "Search Paths")
            .simpleLogToolbar(
                refreshAction: { await viewModel.refreshFromServer() },
                syncAction: { await viewModel.uploadLocalChanges() },
                onAdd: { viewModel.createLocalPath() },
                fetchArchivedAction: { await viewModel.fetchArchivedFromServer() },
                purgeArchivedAction: { viewModel.purgeArchivedFromCache() }
            )
            .sheet(item: $pathToEdit) { path in
                PathDetailSheet(path: path, modelContext: modelContext)
            }
            .onAppear {
                viewModel.setup(modelContext: modelContext)
            }
            .syncingOverlay(viewModel.isLoading)
        }
    }
    
    @ViewBuilder
    private var cityFilterPicker: some View {
        Section("Filter") {
            Picker("City", selection: $selectedCity) {
                Text("All Cities").tag(nil as City?)
                
                ForEach(cities) { city in
                    Text(city.name).tag(city as City?)
                }
            }
        }
    }
    
    @ViewBuilder
    private var pathsList: some View {
        if !unsetPaths.isEmpty && !searchQuery.isActive {
            Section("Needs Configuration / Unset") {
                ForEach(unsetPaths) { path in
                    pathRow(path)
                }
            }
        }
        
        if !validPaths.isEmpty {
            Section(!searchQuery.isActive ? "Paths" : "Search Results") {
                ForEach(validPaths) { path in
                    pathRow(path)
                }
            }
        } else if searchQuery.isActive {
            ContentUnavailableView.search(text: searchText)
        }
    }
    
    @ViewBuilder
    private func pathRow(_ path: Path) -> some View {
        Button(action: {
            pathToEdit = path
        }) {
            PathRowView(
                path: path,
                showSyncStatus: true,
                onToggle: { p in
                    withAnimation(.snappy) {
                        viewModel.updateModel(p) { $0.cache.toggle() }
                    }
                }
            )
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                viewModel.deleteItem(path)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
