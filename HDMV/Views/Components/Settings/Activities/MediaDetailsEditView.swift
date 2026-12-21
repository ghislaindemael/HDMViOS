//
//  MediaDetailsEditView.swift
//  HDMV
//
//  Created by Ghislain Demael on 04.06.2026.
//

import SwiftUI
import HDMVCore
import SwiftData

struct MediaDetailsEditView: View {
    @Binding var metadata: LogDetails?
    
    @Query(sort: \DataMediaItem.name) private var allMediaItems: [DataMediaItem]
    
    @Query(filter: #Predicate<DataMediaItem> { $0.parentRid == nil }, sort: \.name)
    private var rootMediaItems: [DataMediaItem]
    
    @State private var editingIndex: Int? = nil
    @State private var isShowingSheet = false
    
    var body: some View {
        Group {
            if let mediaList = metadata?.media, !mediaList.isEmpty {
                ForEach(mediaList.indices, id: \.self) { index in
                    let mediaDetail = mediaList[index]
                    let catalogueItem = mediaDetail.itemId.flatMap { id in
                        allMediaItems.first(where: { $0.rid == id })
                    }
                    let parentItem = mediaDetail.parentItemId.flatMap { id in
                        allMediaItems.first(where: { $0.rid == id })
                    }
                    
                    Button {
                        editingIndex = index
                        isShowingSheet = true
                    } label: {
                        HStack {
                            if let icon = catalogueItem?.icon ?? parentItem?.icon {
                                IconView(iconString: icon)
                            } else {
                                IconView(iconString: mediaDetail.isOneOffMedia ? "doc.text" : "questionmark.circle", tint: .secondary)
                            }
                            
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(catalogueItem?.name ?? mediaDetail.customTitle ?? "Select an Item...")
                                        .font(.headline)
                                        .foregroundColor((catalogueItem == nil && !mediaDetail.isOneOffMedia) ? .secondary : .primary)
                                    
                                    if mediaDetail.isOneOffMedia {
                                        Text("One-Off")
                                            .font(.caption2)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Capsule().fill(Color.secondary.opacity(0.18)))
                                            .foregroundColor(.secondary)
                                    }
                                }
                                
                                if let creator = mediaDetail.customCreator, !creator.isEmpty {
                                    Text(creator)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                
                                if let progress = mediaDetail.progress, !progress.isEmpty {
                                    Text(progress)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            removeMedia(at: index)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            } else {
                Text("No media linked.")
                    .foregroundColor(.secondary)
            }
            
            Button(action: {
                editingIndex = nil
                isShowingSheet = true
            }) {
                Label("Add Media", systemImage: "plus")
            }
            .sheet(isPresented: $isShowingSheet) {
                MediaItemEditorSheet(
                    metadata: $metadata,
                    index: editingIndex,
                    allMediaItems: allMediaItems,
                    rootMediaItems: rootMediaItems
                )
            }
        }
    }
    
    private func removeMedia(at index: Int) {
        metadata?.media?.remove(at: index)
        if metadata?.media?.isEmpty == true {
            metadata?.media = nil
        }
    }
}

private enum MediaEntryMode: String, CaseIterable, Identifiable {
    case catalogue = "Catalogue"
    case oneOff = "One-Off"
    var id: String { rawValue }
}

struct MediaItemEditorSheet: View {
    @Binding var metadata: LogDetails?
    let index: Int?
    
    let allMediaItems: [DataMediaItem]
    let rootMediaItems: [DataMediaItem]
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @State private var mode: MediaEntryMode = .catalogue
    @State private var localItemId: Int? = nil
    @State private var localCustomTitle: String = ""
    @State private var localCustomCreator: String = ""
    @State private var localParentItemId: Int? = nil
    @State private var localURL: String = ""
    
    @State private var localProgress: String = ""
    @State private var localSeason: Int?
    @State private var localEpisode: Int?
    @State private var localTome: Int?
    @State private var localPercentage: Int?
    @State private var localTime: Int?
    
    @State private var hasInitialized = false
    
    private var canSave: Bool {
        switch mode {
        case .catalogue:
            return (localItemId ?? 0) > 0
        case .oneOff:
            return !localCustomTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section {
                    Picker("Type", selection: $mode) {
                        ForEach(MediaEntryMode.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                
                if mode == .catalogue {
                    Section("Catalogue Item") {
                        NavigationLink(destination: GenericTreeSelectorView(
                            items: rootMediaItems,
                            childrenKeyPath: \.optionalChildren,
                            selection: Binding(
                                get: { localItemId.flatMap { id in allMediaItems.first(where: { $0.rid == id }) } },
                                set: { localItemId = $0?.rid }
                            ),
                            title: "Select Item",
                            noneButtonText: "None"
                        )) {
                            HStack {
                                Text("Cultural Item")
                                Spacer()
                                if let id = localItemId, let item = allMediaItems.first(where: { $0.rid == id }) {
                                    Text(item.name).foregroundColor(.secondary)
                                } else {
                                    Text("Select...").foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                } else {
                    Section("One-Off Media") {
                        TextField("Title (e.g. article, movie, video)", text: $localCustomTitle)
                        TextField("Creator / Source (optional)", text: $localCustomCreator)
                        TextField("URL (optional)", text: $localURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        
                        NavigationLink(destination: GenericTreeSelectorView(
                            items: rootMediaItems,
                            childrenKeyPath: \.optionalChildren,
                            selection: Binding(
                                get: { localParentItemId.flatMap { id in allMediaItems.first(where: { $0.rid == id }) } },
                                set: { localParentItemId = $0?.rid }
                            ),
                            title: "Category (Optional)",
                            noneButtonText: "None"
                        )) {
                            HStack {
                                Text("Category")
                                Spacer()
                                if let pid = localParentItemId, let cat = allMediaItems.first(where: { $0.rid == pid }) {
                                    Text(cat.name).foregroundColor(.secondary)
                                } else {
                                    Text("None").foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    
                    if !localCustomTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Section {
                            Button {
                                promoteToCatalogue()
                            } label: {
                                Label("Promote to Catalogue", systemImage: "arrow.up.forward.app")
                            }
                        } footer: {
                            Text("Creates a reusable DataMediaItem so you can track multiple sessions or re-reads.")
                        }
                    }
                }
                
                Section("Structured Tracking") {
                    HStack {
                        TextField("Season", value: $localSeason, format: .number)
                            .keyboardType(.numberPad)
                        Divider()
                        TextField("Episode", value: $localEpisode, format: .number)
                            .keyboardType(.numberPad)
                    }
                    TextField("Tome / Volume", value: $localTome, format: .number)
                        .keyboardType(.numberPad)
                    
                    HStack {
                        TextField("Completion %", value: $localPercentage, format: .number)
                            .keyboardType(.numberPad)
                        Divider()
                        TextField("Time (mins)", value: $localTime, format: .number)
                            .keyboardType(.numberPad)
                    }
                }
                
                Section("Custom Notes / Progress") {
                    TextEditor(text: $localProgress)
                        .frame(minHeight: 80)
                }
            }
            .navigationTitle(index == nil ? "Add Media" : "Edit Media")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveChanges()
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                if !hasInitialized {
                    if let idx = index, let detail = metadata?.media?[safe: idx] {
                        mode = detail.isOneOffMedia ? .oneOff : .catalogue
                        localItemId = detail.itemId
                        localCustomTitle = detail.customTitle ?? ""
                        localCustomCreator = detail.customCreator ?? ""
                        localParentItemId = detail.parentItemId
                        localURL = detail.url ?? ""
                        localProgress = detail.progress ?? ""
                        localSeason = detail.season
                        localEpisode = detail.episode
                        localTome = detail.tome
                        localPercentage = detail.percentage
                        localTime = detail.time
                    }
                    hasInitialized = true
                }
            }
        }
    }
    
    private func promoteToCatalogue() {
        let title = localCustomTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        
        var metadataDict: [String: String] = [:]
        let creator = localCustomCreator.trimmingCharacters(in: .whitespacesAndNewlines)
        if !creator.isEmpty { metadataDict["author"] = creator }
        let trimmedURL = localURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedURL.isEmpty { metadataDict["url"] = trimmedURL }
        
        var metadataString: String? = nil
        if !metadataDict.isEmpty, let data = try? JSONEncoder().encode(metadataDict) {
            metadataString = String(data: data, encoding: .utf8)
        }
        
        let newItem = DataMediaItem(
            name: title,
            parentRid: localParentItemId,
            selectable: true,
            metadataString: metadataString,
            syncStatus: .unsynced
        )
        modelContext.insert(newItem)
        try? modelContext.save()
        
        if let rid = newItem.rid {
            localItemId = rid
            mode = .catalogue
        }
    }
    
    private func saveChanges() {
        var entry = MediaDetails(
            itemId: mode == .catalogue ? localItemId : nil,
            customTitle: mode == .oneOff ? localCustomTitle : nil,
            customCreator: mode == .oneOff ? localCustomCreator : nil,
            parentItemId: mode == .oneOff ? localParentItemId : nil,
            url: mode == .oneOff ? localURL : nil,
            progress: localProgress.isEmpty ? nil : localProgress,
            season: localSeason,
            episode: localEpisode,
            tome: localTome,
            percentage: localPercentage,
            time: localTime
        )
        entry.cleanEmptyFields()
        guard entry.isValid else { return }
        
        var tempMetadata = metadata ?? LogDetails()
        var tempMedia = tempMetadata.media ?? []
        if let idx = index, idx < tempMedia.count {
            tempMedia[idx] = entry
        } else {
            tempMedia.append(entry)
        }
        tempMetadata.media = tempMedia
        metadata = tempMetadata
    }
}

extension Collection {
    subscript(safe index: Index) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}
