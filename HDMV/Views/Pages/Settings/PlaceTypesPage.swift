//
//  PlaceTypesPage.swift
//  HDMV
//

import SwiftUI
import HDMVCore
import SwiftData

struct PlaceTypesPage: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var viewModel = PlaceTypesPageViewModel()
    
    @State private var placeTypeToEdit: PlaceType?
    @State private var searchText: String = ""
    @State private var expandedPaths: Set<String> = []
    
    private var searchQuery: CatalogueSearchQuery {
        CatalogueSearchQuery(searchText)
    }
    
    private var filteredPlaceTypes: [PlaceType] {
        guard searchQuery.isActive else { return viewModel.items }
        return viewModel.items.filter { type in
            searchQuery.matches(cache: type.cache) { query in
                type.name.localizedCaseInsensitiveContains(query) ||
                type.slug.localizedCaseInsensitiveContains(query) ||
                (type.category?.localizedCaseInsensitiveContains(query) ?? false)
            }
        }
    }
    
    private var unsetPlaceTypes: [PlaceType] {
        filteredPlaceTypes.filter { $0.name == "Unset" || $0.name.isEmpty }
    }
    
    private var validPlaceTypes: [PlaceType] {
        filteredPlaceTypes.filter { $0.name != "Unset" && !$0.name.isEmpty }
    }
    
    private var folderTree: CategoryFolderTreeResult<PlaceType> {
        CategoryFolderNode.buildTree(
            from: validPlaceTypes,
            category: { $0.category },
            uncategorizedFolderName: nil,
            itemSort: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        )
    }
    
    private var allFoldersExpanded: Bool {
        let allIds = folderTree.allFolderIds
        return !allIds.isEmpty && allIds.isSubset(of: expandedPaths)
    }
    
    private func toggleExpandAll() {
        withAnimation(.snappy) {
            if allFoldersExpanded {
                expandedPaths.removeAll()
            } else {
                expandedPaths = folderTree.allFolderIds
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            List {
                if !unsetPlaceTypes.isEmpty {
                    Section("Needs Configuration / Unset") {
                        ForEach(unsetPlaceTypes) { type in
                            placeTypeRow(type)
                        }
                    }
                }
                
                if !folderTree.folders.isEmpty {
                    Section("Categories") {
                        ForEach(folderTree.folders) { folder in
                            CategoryFolderNodeView(
                                node: folder,
                                expandedPaths: $expandedPaths,
                                forceExpand: searchQuery.isActive
                            ) { type in
                                placeTypeRow(type)
                            }
                        }
                    }
                }
                
                if !folderTree.rootItems.isEmpty {
                    Section(folderTree.folders.isEmpty ? "Place Types" : "Uncategorized") {
                        ForEach(folderTree.rootItems) { type in
                            placeTypeRow(type)
                        }
                    }
                }
                
                if validPlaceTypes.isEmpty && unsetPlaceTypes.isEmpty && searchQuery.isActive {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .navigationTitle("Place Types")
            .catalogueSearchable(text: $searchText, prompt: "Search Place Types")
            .logPageToolbar(
                refreshAction: { await viewModel.refreshFromServer() },
                syncAction: { await viewModel.uploadLocalChanges() },
                onAdd: { viewModel.createPlaceType() },
                fetchArchivedAction: { await viewModel.fetchArchivedFromServer() },
                purgeArchivedAction: { viewModel.purgeArchivedFromCache() },
                trailingOptions: {
                    if !folderTree.folders.isEmpty {
                        Button(action: toggleExpandAll) {
                            Label(
                                allFoldersExpanded ? "Collapse All" : "Expand All",
                                systemImage: allFoldersExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
                            )
                        }
                    }
                }
            )
            .onAppear {
                viewModel.setup(modelContext: modelContext)
            }
            .sheet(item: $placeTypeToEdit, onDismiss: {
                viewModel.fetchFromCache()
            }) { type in
                PlaceTypeDetailSheet(placeType: type, modelContext: modelContext)
            }
            .syncingOverlay(viewModel.isLoading)
        }
    }
    
    @ViewBuilder
    private func placeTypeRow(_ placeType: PlaceType) -> some View {
        Button {
            placeTypeToEdit = placeType
        } label: {
            PlaceTypeRowView(placeType: placeType) { t in
                withAnimation(.snappy) {
                    viewModel.updateModel(t) { $0.cache.toggle() }
                }
            }
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                viewModel.deleteItem(placeType)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
