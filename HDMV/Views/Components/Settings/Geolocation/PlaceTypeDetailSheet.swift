//
//  PlaceTypeDetailSheet.swift
//  HDMV
//

import SwiftUI
import HDMVCore
import SwiftData

struct PlaceTypeDetailSheet: View {
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @StateObject private var viewModel: PlaceTypeDetailSheetViewModel
    @Query private var allPlaceTypes: [PlaceType]
    let placeType: PlaceType
    
    init(placeType: PlaceType, modelContext: ModelContext) {
        self.placeType = placeType
        _viewModel = StateObject(wrappedValue: PlaceTypeDetailSheetViewModel(
            model: placeType,
            modelContext: modelContext
        ))
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section("Basics") {
                    TextField("Name", text: $viewModel.editor.name)
                    TextField("Slug", text: $viewModel.editor.slug)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    HStack {
                        TextField("Icon", text: Binding(
                            get: { viewModel.editor.icon ?? "" },
                            set: { viewModel.editor.icon = $0.isEmpty ? nil : $0 }
                        ))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        Spacer()
                        IconView(iconString: viewModel.editor.icon ?? "")
                    }
                    CategoryPathField(
                        category: $viewModel.editor.category,
                        existingCategories: allPlaceTypes.map(\.category)
                    )
                }
                
                Section("Options") {
                    Toggle("Allow Secondary Place Types", isOn: $viewModel.editor.allowsSecondaryTypes)
                    Text("When enabled, places using this as their primary type can also be assigned secondary place types.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                UsageSectionView(
                    isCached: $viewModel.editor.cache,
                    isArchived: $viewModel.editor.archived
                )
            }
            .navigationTitle("Edit Place Type")
            .navigationBarTitleDisplayMode(.inline)
            .standardSheetToolbar {
                viewModel.onDone()
            }
        }
    }
}
