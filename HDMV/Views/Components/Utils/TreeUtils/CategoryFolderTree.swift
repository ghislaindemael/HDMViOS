//
//  CategoryFolderTree.swift
//  HDMV
//

import SwiftUI

// MARK: - Path Utilities

enum CategoryPathUtils {
    
    /// Splits a raw category string like `"Folder1 / Folder2"` into clean path segments `["Folder1", "Folder2"]`.
    static func parseSegments(_ rawCategory: String?) -> [String] {
        guard let raw = rawCategory else { return [] }
        return raw
            .split(separator: "/")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
    
    /// Normalizes a raw category path into `"Folder1/Folder2"` or returns `nil` if empty.
    static func normalize(_ rawCategory: String?) -> String? {
        let segments = parseSegments(rawCategory)
        return segments.isEmpty ? nil : segments.joined(separator: "/")
    }
    
    /// Collects all unique normalized category paths and intermediate folder prefixes for quick-pick suggestions.
    static func allPathPrefixes(from categories: [String?]) -> [String] {
        var prefixes = Set<String>()
        for raw in categories {
            let segments = parseSegments(raw)
            guard !segments.isEmpty else { continue }
            var current: [String] = []
            for segment in segments {
                current.append(segment)
                prefixes.insert(current.joined(separator: "/"))
            }
        }
        return prefixes.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}

// MARK: - Tree Model

struct CategoryFolderNode<Item: Identifiable>: Identifiable {
    let id: String // Full normalized path, e.g. "Transit/Metro"
    let name: String // Single folder segment, e.g. "Metro"
    let depth: Int
    var subfolders: [CategoryFolderNode<Item>]
    var items: [Item]
    
    var totalItemCount: Int {
        items.count + subfolders.reduce(0) { $0 + $1.totalItemCount }
    }
    
    var allFolderIds: Set<String> {
        var ids: Set<String> = [id]
        for subfolder in subfolders {
            ids.formUnion(subfolder.allFolderIds)
        }
        return ids
    }
}

struct CategoryFolderTreeResult<Item: Identifiable> {
    let folders: [CategoryFolderNode<Item>]
    let rootItems: [Item]
    
    var allFolderIds: Set<String> {
        folders.reduce(into: Set<String>()) { result, node in
            result.formUnion(node.allFolderIds)
        }
    }
    
    var isEmpty: Bool {
        folders.isEmpty && rootItems.isEmpty
    }
}

private final class MutableCategoryFolderNode<Item: Identifiable> {
    let id: String
    let name: String
    let depth: Int
    var children: [String: MutableCategoryFolderNode<Item>] = [:]
    var items: [Item] = []
    
    init(id: String, name: String, depth: Int) {
        self.id = id
        self.name = name
        self.depth = depth
    }
    
    func freeze(itemSort: (Item, Item) -> Bool) -> CategoryFolderNode<Item> {
        let sortedSubfolders = children.values
            .map { $0.freeze(itemSort: itemSort) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let sortedItems = items.sorted(by: itemSort)
        return CategoryFolderNode(
            id: id,
            name: name,
            depth: depth,
            subfolders: sortedSubfolders,
            items: sortedItems
        )
    }
}

extension CategoryFolderNode {
    
    /// Builds a nested folder tree from items using slash-separated category strings (`"Folder1/Folder2"`).
    /// - Parameters:
    ///   - items: Items to organize.
    ///   - category: Extracts the optional category string for an item.
    ///   - uncategorizedFolderName: If non-nil (e.g. `"General"`), items without a category are placed in that folder; if `nil`, they are returned in `rootItems`.
    ///   - itemSort: Sort comparator applied to items within each folder and at the root.
    static func buildTree(
        from items: [Item],
        category: (Item) -> String?,
        uncategorizedFolderName: String? = "General",
        itemSort: (Item, Item) -> Bool
    ) -> CategoryFolderTreeResult<Item> {
        var topLevel: [String: MutableCategoryFolderNode<Item>] = [:]
        var uncategorizedItems: [Item] = []
        
        for item in items {
            var segments = CategoryPathUtils.parseSegments(category(item))
            if segments.isEmpty {
                if let fallback = uncategorizedFolderName {
                    segments = [fallback]
                } else {
                    uncategorizedItems.append(item)
                    continue
                }
            }
            
            var currentMap = topLevel
            var parentNode: MutableCategoryFolderNode<Item>? = nil
            var pathParts: [String] = []
            
            for (index, segment) in segments.enumerated() {
                pathParts.append(segment)
                let key = segment.lowercased()
                let node: MutableCategoryFolderNode<Item>
                if let existing = currentMap[key] {
                    node = existing
                } else {
                    let fullPath = pathParts.joined(separator: "/")
                    node = MutableCategoryFolderNode(id: fullPath, name: segment, depth: index)
                    if let parent = parentNode {
                        parent.children[key] = node
                    } else {
                        topLevel[key] = node
                    }
                }
                parentNode = node
                currentMap = node.children
            }
            
            parentNode?.items.append(item)
        }
        
        let folders = topLevel.values
            .map { $0.freeze(itemSort: itemSort) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let sortedRootItems = uncategorizedItems.sorted(by: itemSort)
        
        return CategoryFolderTreeResult(folders: folders, rootItems: sortedRootItems)
    }
}

// MARK: - Recursive Disclosure View

struct CategoryFolderNodeView<Item: Identifiable, RowContent: View>: View {
    let node: CategoryFolderNode<Item>
    @Binding var expandedPaths: Set<String>
    var forceExpand: Bool = false
    @ViewBuilder let rowContent: (Item) -> RowContent
    
    private var isExpandedBinding: Binding<Bool> {
        Binding(
            get: {
                if forceExpand { return true }
                return expandedPaths.contains(node.id)
            },
            set: { isExpanded in
                if isExpanded {
                    expandedPaths.insert(node.id)
                } else {
                    expandedPaths.remove(node.id)
                }
            }
        )
    }
    
    var body: some View {
        DisclosureGroup(isExpanded: isExpandedBinding) {
            ForEach(node.subfolders) { subfolder in
                AnyView(
                    CategoryFolderNodeView(
                        node: subfolder,
                        expandedPaths: $expandedPaths,
                        forceExpand: forceExpand,
                        rowContent: rowContent
                    )
                )
            }
            ForEach(node.items) { item in
                rowContent(item)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: node.depth == 0 ? "folder" : "folder.fill")
                    .font(node.depth == 0 ? .body : .subheadline)
                    .foregroundStyle(node.depth == 0 ? .blue : .blue.opacity(0.75))
                Text(node.name)
                    .font(node.depth == 0 ? .headline : .subheadline.weight(.semibold))
                Spacer()
                Text("\(node.totalItemCount)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(Capsule())
            }
        }
    }
}

// MARK: - Category Path Input Field

struct CategoryPathField: View {
    @Binding var category: String?
    var existingCategories: [String?] = []
    var placeholder: String = "Category (e.g. Folder1/Folder2)"
    
    private var allSuggestions: [String] {
        CategoryPathUtils.allPathPrefixes(from: existingCategories)
    }
    
    private var filteredSuggestions: [String] {
        let trimmed = (category ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return allSuggestions
        }
        return allSuggestions.filter { suggestion in
            suggestion.localizedCaseInsensitiveContains(trimmed) &&
            suggestion.caseInsensitiveCompare(trimmed) != .orderedSame
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TextField(placeholder, text: Binding(
                    get: { category ?? "" },
                    set: { category = $0.isEmpty ? nil : $0 }
                ))
                
                if let current = category, !current.isEmpty {
                    Button {
                        category = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            
            if !filteredSuggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(filteredSuggestions, id: \.self) { suggestion in
                            Button {
                                category = suggestion
                            } label: {
                                Label(suggestion, systemImage: "folder")
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.blue.opacity(0.1))
                                    .foregroundStyle(.blue)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}
