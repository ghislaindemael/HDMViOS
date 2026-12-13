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
    
    @State private var editingIndex: Int = 0
    @State private var isShowingSheet = false
    
    var body: some View {
        Group {
            if let mediaList = metadata?.media, !mediaList.isEmpty {
                ForEach(mediaList.indices, id: \.self) { index in
                    let mediaDetail = mediaList[index]
                    let item = allMediaItems.first(where: { $0.rid == mediaDetail.itemId })
                    
                    Button {
                        editingIndex = index
                        isShowingSheet = true
                    } label: {
                        HStack {
                            if let icon = item?.icon {
                                IconView(iconString: icon)
                            } else {
                                IconView(iconString: "questionmark.circle", tint: .secondary)
                            }
                            
                            VStack(alignment: .leading) {
                                Text(item?.name ?? "Select an Item...")
                                    .font(.headline)
                                    .foregroundColor(item == nil ? .secondary : .primary)
                                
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
                addBlankMedia()
            }) {
                Label("Add Cultural Item", systemImage: "plus")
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
    
    private func addBlankMedia() {
        if metadata == nil {
            metadata = LogDetails()
        }
        if metadata?.media == nil {
            metadata?.media = []
        }
        // Use itemId 0 or an invalid ID to represent a blank unselected item
        metadata?.media?.append(MediaDetails(itemId: -1, progress: nil))
    }
    
    private func removeMedia(at index: Int) {
        metadata?.media?.remove(at: index)
        if metadata?.media?.isEmpty == true {
            metadata?.media = nil
        }
    }
}



struct MediaItemEditorSheet: View {
    @Binding var metadata: LogDetails?
    let index: Int
    
    let allMediaItems: [DataMediaItem]
    let rootMediaItems: [DataMediaItem]
    
    @Environment(\.dismiss) private var dismiss
    @State private var localProgress: String = ""
    @State private var localSeason: Int?
    @State private var localEpisode: Int?
    @State private var localTome: Int?
    @State private var localPercentage: Int?
    @State private var localTime: Int?
    
    @State private var localItemId: Int = 0
    
    @State private var hasInitialized = false
    
    var body: some View {
        NavigationView {
            Form {
                Section("Item") {
                    NavigationLink(destination: GenericTreeSelectorView(
                        items: rootMediaItems,
                        childrenKeyPath: \.optionalChildren,
                        selection: Binding(
                            get: { allMediaItems.first(where: { $0.rid == localItemId }) },
                            set: { if let newRid = $0?.rid { localItemId = newRid } }
                        ),
                        title: "Select Item",
                        noneButtonText: "Cancel"
                    )) {
                        HStack {
                            Text("Cultural Item")
                            Spacer()
                            if let item = allMediaItems.first(where: { $0.rid == localItemId }) {
                                Text(item.name).foregroundColor(.secondary)
                            }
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
                        .frame(minHeight: 100)
                }
            }
            .navigationTitle("Edit Linked Item")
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
                }
            }
            .onAppear {
                if !hasInitialized {
                    if let detail = metadata?.media?[safe: index] {
                        localProgress = detail.progress ?? ""
                        localSeason = detail.season
                        localEpisode = detail.episode
                        localTome = detail.tome
                        localPercentage = detail.percentage
                        localTime = detail.time
                        localItemId = detail.itemId
                    }
                    hasInitialized = true
                }
            }
        }
    }
    
    private func saveChanges() {
        if var tempMetadata = metadata,
           var tempMedia = tempMetadata.media,
           index < tempMedia.count {
            tempMedia[index].progress = localProgress.isEmpty ? nil : localProgress
            tempMedia[index].season = localSeason
            tempMedia[index].episode = localEpisode
            tempMedia[index].tome = localTome
            tempMedia[index].percentage = localPercentage
            tempMedia[index].time = localTime
            tempMedia[index].itemId = localItemId
            tempMetadata.media = tempMedia
            metadata = tempMetadata
        }
    }
}

extension Collection {
    subscript(safe index: Index) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}

