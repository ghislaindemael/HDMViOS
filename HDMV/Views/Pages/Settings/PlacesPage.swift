//
//  PlacesPage.swift
//  HDMV
//
//  Created by Ghislain Demael on 20.06.2025.
//

import SwiftUI
import HDMVCore
import SwiftData

struct PlacesPage: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = PlacesPageViewModel()
    
    var initialCity: City? = nil
    var isSheet: Bool = false
    
    @Query(FetchDescriptor<City>(
        predicate: #Predicate { $0.cache == true },
        sortBy: [SortDescriptor(\.name)]))
    private var cities: [City]
    
    @State private var placeToEdit: Place?
    @State private var searchText: String = ""
    @State private var didApplyInitialCity: Bool = false
    
    private var searchQuery: CatalogueSearchQuery {
        CatalogueSearchQuery(searchText)
    }
    
    private var unsetPlaces: [Place] {
        viewModel.places.filter { $0.name.isUnset() }
    }
    
    private var validPlaces: [Place] {
        if searchQuery.isActive {
            return viewModel.places.filter { place in
                place.name.isNotUnset() && searchQuery.matches(cache: place.cache) { query in
                    place.name.localizedCaseInsensitiveContains(query) ||
                    (place.city?.name.localizedCaseInsensitiveContains(query) ?? false) ||
                    (place.address?.localizedCaseInsensitiveContains(query) ?? false)
                }
            }
        }
        return viewModel.filteredPlaces.filter { $0.name.isNotUnset() }
    }

    var body: some View {
        NavigationStack {
            Form {
                if !searchQuery.isActive {
                    cityFilter
                }
                placesList
            }
            .navigationTitle("Places")
            .catalogueSearchable(text: $searchText, prompt: "Search Places")
            .simpleLogToolbar(
                refreshAction: { await viewModel.refreshFromServer() },
                syncAction: { await viewModel.uploadLocalChanges() },
                onAdd: { viewModel.createPlace() },
                fetchArchivedAction: { await viewModel.fetchArchivedFromServer() },
                purgeArchivedAction: { viewModel.purgeArchivedFromCache() }
            )
            .toolbar {
                if isSheet {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
            .onAppear {
                viewModel.setup(modelContext: modelContext)
                if !didApplyInitialCity, let initialCity = initialCity {
                    viewModel.selectedCity = initialCity
                    didApplyInitialCity = true
                }
            }
            .sheet(item: $placeToEdit, onDismiss: {
                viewModel.fetchFromCache()
            }) { place in
                PlaceDetailSheet(place: place, modelContext: modelContext)
            }
        }
    }
    
    
    @ViewBuilder
    private var cityFilter: some View {
        Section("City Filter") {
            Picker("City", selection: $viewModel.selectedCity) {
                Text("Select").tag(nil as City?)
                if let selected = viewModel.selectedCity, !cities.contains(where: { $0.id == selected.id }) {
                    Text("\(selected.name) (Uncached)").tag(selected as City?)
                }
                ForEach(cities) { city in
                    Text(city.name).tag(city as City?)
                }
            }
        }
    }
    
    @ViewBuilder
    private var placesList: some View {
        if !unsetPlaces.isEmpty && !searchQuery.isActive {
            Section("Needs Configuration / Unset") {
                ForEach(unsetPlaces) { place in
                    placeRow(place)
                }
                .onDelete { offsets in
                    for index in offsets {
                        viewModel.deletePlace(unsetPlaces[index])
                    }
                }
            }
        }
        
        let favorites = validPlaces.filter { $0.isFavorite }
        let others = validPlaces.filter { !$0.isFavorite }
        
        if !favorites.isEmpty {
            Section("Favorites") {
                ForEach(favorites) { place in
                    placeRow(place)
                }
                .onDelete { offsets in
                    for index in offsets {
                        viewModel.deletePlace(favorites[index])
                    }
                }
            }
        }
        
        if !others.isEmpty {
            Section(!searchQuery.isActive ? (favorites.isEmpty ? "Places" : "Other Places") : (favorites.isEmpty ? "Search Results" : "Other Results")) {
                ForEach(others) { place in
                    placeRow(place)
                }
                .onDelete { offsets in
                    for index in offsets {
                        viewModel.deletePlace(others[index])
                    }
                }
            }
        }
        
        if validPlaces.isEmpty && searchQuery.isActive {
            ContentUnavailableView.search(text: searchText)
        }
    }
    
    @ViewBuilder
    private func placeRow(_ place: Place) -> some View {
        Button(action: {
            placeToEdit = place
        }) {
            PlaceRowView(
                place: place,
                onCacheToggle: { p in
                    withAnimation(.snappy) {
                        viewModel.updateModel(p) { concretePlace in
                            concretePlace.cache.toggle()
                        }
                    }
                },
                onFavoriteToggle: { p in
                    withAnimation(.snappy) {
                        viewModel.updateModel(p) { concretePlace in
                            concretePlace.isFavorite.toggle()
                        }
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }
    
}

#Preview {
    let container: ModelContainer = {
        let schema = Schema([Country.self, City.self, Place.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            let context = container.mainContext
            
            let switzerland = Country(slug: "ch", name: "Switzerland")
            context.insert(switzerland)
            
            let geneva = City(rid: 10, slug: "geneva", name: "Geneva", countryRid: 1)
            let zurich = City(rid: 11, slug: "zurich", name: "Zürich", countryRid: 1)
            context.insert(geneva)
            context.insert(zurich)
            
            context.insert(Place(rid: 100, name: "Jet d'Eau", cityRid: 10))
            context.insert(Place(rid: 101, name: "CERN", cityRid: 10))
            
            return container
        } catch { fatalError("Failed to create container: \(error)") }
    }()
    
    PlacesPage()
        .modelContainer(container)
        .environmentObject(SettingsStore())
}
