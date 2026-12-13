//
//  MultiPlaceTypeSelectorView.swift
//  HDMV
//

import SwiftUI
import HDMVCore
import SwiftData

struct MultiPlaceTypeSelectorView: View {
    @Query(FetchDescriptor<PlaceType>(
        predicate: #Predicate { $0.cache == true && $0.archived == false },
        sortBy: [SortDescriptor(\.name)]))
    private var allPlaceTypes: [PlaceType]
    
    @Binding var selectedRids: [Int]
    var excludedRid: Int? = nil
    var title: String = "Select Place Types"
    
    @State private var searchText: String = ""
    @State private var expandedPaths: Set<String> = []
    
    private var availablePlaceTypes: [PlaceType] {
        allPlaceTypes.filter { type in
            guard type.rid != nil else { return false }
            if let excluded = excludedRid, type.rid == excluded {
                return false
            }
            if searchText.isEmpty {
                return true
            }
            return type.name.localizedCaseInsensitiveContains(searchText) ||
                type.slug.localizedCaseInsensitiveContains(searchText) ||
                (type.category?.localizedCaseInsensitiveContains(searchText) ?? false)
        }
    }
    
    private var folderTree: CategoryFolderTreeResult<PlaceType> {
        CategoryFolderNode.buildTree(
            from: availablePlaceTypes,
            category: { $0.category },
            uncategorizedFolderName: nil,
            itemSort: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        )
    }
    
    @ViewBuilder
    private func placeTypeRow(_ type: PlaceType) -> some View {
        if let rid = type.rid {
            Button {
                toggleSelection(for: rid)
            } label: {
                HStack(spacing: 10) {
                    if let icon = type.icon, !icon.isEmpty {
                        IconView(iconString: icon, size: 16)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(type.name)
                            .foregroundStyle(.primary)
                        Text(type.slug)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    
                    if selectedRids.contains(rid) {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.blue)
                            .fontWeight(.bold)
                    }
                }
            }
        }
    }
    
    var body: some View {
        List {
            if availablePlaceTypes.isEmpty {
                ContentUnavailableView(
                    "No Place Types",
                    systemImage: "tag.slash",
                    description: Text("Add cached place types in Settings → Place Types first.")
                )
            } else {
                ForEach(folderTree.folders) { folder in
                    CategoryFolderNodeView(
                        node: folder,
                        expandedPaths: $expandedPaths,
                        forceExpand: !searchText.isEmpty
                    ) { type in
                        placeTypeRow(type)
                    }
                }
                
                ForEach(folderTree.rootItems) { type in
                    placeTypeRow(type)
                }
            }
        }
        .searchable(text: $searchText, prompt: "Search place types...")
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func toggleSelection(for rid: Int) {
        if let index = selectedRids.firstIndex(of: rid) {
            selectedRids.remove(at: index)
        } else {
            selectedRids.append(rid)
        }
    }
}
