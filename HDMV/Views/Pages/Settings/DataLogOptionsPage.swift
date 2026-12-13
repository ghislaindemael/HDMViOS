//
//  DataLogOptionsPage.swift
//  HDMV
//
//  Created by Ghislain Demael on 05.06.2026.
//

import SwiftUI
import HDMVCore
import SwiftData

struct DataLogOptionsPage: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var viewModel = DataLogOptionsPageViewModel()
    
    @Query(FetchDescriptor<DataLogOption>(
        sortBy: [SortDescriptor(\.slug)]))
    private var options: [DataLogOption]
    
    @State private var optionToEdit: DataLogOption?
    @State private var searchText: String = ""
    @State private var expandedCategories: Set<String> = []
    
    private var searchQuery: CatalogueSearchQuery {
        CatalogueSearchQuery(searchText)
    }
    
    private var filteredOptions: [DataLogOption] {
        guard searchQuery.isActive else { return options }
        return options.filter { option in
            searchQuery.matches(cache: option.cache) { query in
                option.name.localizedCaseInsensitiveContains(query) ||
                option.slug.localizedCaseInsensitiveContains(query) ||
                (option.category?.localizedCaseInsensitiveContains(query) ?? false)
            }
        }
    }
    
    private var unsetOptions: [DataLogOption] {
        filteredOptions.filter { $0.slug.hasPrefix("!") || $0.slug == "unset" }
    }
    
    private var categorizedOptions: [DataLogOption] {
        filteredOptions.filter { !$0.slug.hasPrefix("!") && $0.slug != "unset" }
    }
    
    private var folderTree: CategoryFolderTreeResult<DataLogOption> {
        CategoryFolderNode.buildTree(
            from: categorizedOptions,
            category: { $0.category },
            uncategorizedFolderName: "General",
            itemSort: { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        )
    }
    
    private var allCategoriesExpanded: Bool {
        let allIds = folderTree.allFolderIds
        return !allIds.isEmpty && allIds.isSubset(of: expandedCategories)
    }
    
    private func toggleExpandAll() {
        withAnimation(.snappy) {
            if allCategoriesExpanded {
                expandedCategories.removeAll()
            } else {
                expandedCategories = folderTree.allFolderIds
            }
        }
    }
    
    private var searchBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search options", text: $searchText)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(UIColor.secondarySystemBackground))
            .cornerRadius(10)
            
            Button(action: toggleExpandAll) {
                Image(systemName: allCategoriesExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .foregroundStyle(.blue)
                    .padding(8)
                    .background(Color(UIColor.secondarySystemBackground))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }
    
    @ViewBuilder
    private func optionRow(_ option: DataLogOption) -> some View {
        Button(action: { optionToEdit = option }) {
            DataLogOptionRowView(option: option) { opt in
                withAnimation(.snappy) {
                    viewModel.updateModel(opt) { concreteOpt in
                        concreteOpt.cache.toggle()
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                withAnimation {
                    viewModel.deleteOption(option)
                }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .contextMenu {
            Button {
                optionToEdit = option
            } label: {
                Label("Edit Option", systemImage: "pencil")
            }
            
            Button(role: .destructive) {
                withAnimation {
                    viewModel.deleteOption(option)
                }
            } label: {
                Label("Delete Option", systemImage: "trash")
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !options.isEmpty {
                    searchBar
                }
                
                List {
                    if !unsetOptions.isEmpty {
                        Section {
                            ForEach(unsetOptions) { option in
                                optionRow(option)
                            }
                        } header: {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .foregroundStyle(.orange)
                                Text("New / Unset")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.orange)
                                Spacer()
                                Text("\(unsetOptions.count)")
                                    .font(.caption2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.15))
                                    .foregroundStyle(.orange)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    
                    ForEach(folderTree.folders) { folder in
                        CategoryFolderNodeView(
                            node: folder,
                            expandedPaths: $expandedCategories,
                            forceExpand: searchQuery.isActive
                        ) { option in
                            optionRow(option)
                        }
                    }
                }
                .overlay {
                    if options.isEmpty {
                        ContentUnavailableView(
                            "No Log Options",
                            systemImage: "list.bullet.rectangle",
                            description: Text("Tap '+' to create your first option.")
                        )
                    } else if filteredOptions.isEmpty {
                        ContentUnavailableView.search(text: searchText)
                    }
                }
            }
            .navigationTitle("Log Options")
            .logPageToolbar(
                refreshAction: { await viewModel.refreshFromServer() },
                syncAction: { await viewModel.uploadLocalChanges() },
                onAdd: handleAddOption,
                fetchArchivedAction: { await viewModel.fetchArchivedFromServer() },
                purgeArchivedAction: { viewModel.purgeArchivedFromCache() },
                trailingOptions: {
                    Button(action: toggleExpandAll) {
                        Label(
                            allCategoriesExpanded ? "Collapse All" : "Expand All",
                            systemImage: allCategoriesExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
                        )
                    }
                }
            )
            .onAppear {
                viewModel.setup(modelContext: modelContext)
            }
            .sheet(item: $optionToEdit) { option in
                DataLogOptionDetailSheet(option: option, modelContext: modelContext)
            }
            .syncingOverlay(viewModel.isLoading)
        }
    }
    
    private func handleAddOption() {
        viewModel.createOption()
    }
}
