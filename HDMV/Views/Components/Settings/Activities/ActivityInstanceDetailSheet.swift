//
//  ActivityInstanceDetailSheet.swift
//  HDMV
//
//  Created by Ghislain Demael on 01.08.2025.
//

import SwiftUI
import HDMVCore
import SwiftData

struct ActivityInstanceDetailSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @StateObject var viewModel: ActivityInstanceDetailSheetViewModel
    @State private var isShowingOptionSelector: Bool = false
    @State private var isShowingOneTimePlaceSheet: Bool = false
    
    let instance: ActivityInstance
    
    private var selectedActivity: Activity? {
        viewModel.editor.activity
    }
    
    init(
        instance: ActivityInstance,
        modelContext: ModelContext
    ) {
        self.instance = instance
        _viewModel = StateObject(wrappedValue: ActivityInstanceDetailSheetViewModel(
            model: instance,
            modelContext: modelContext
        ))
    }
    

    var body: some View {
        NavigationView {
            Form {
                
                TimeSection(
                    editor: $viewModel.editor,
                    startTimeZone: viewModel.editor.resolvedStartTimeZone(for: instance, in: modelContext),
                    endTimeZone: viewModel.editor.resolvedEndTimeZone(for: instance, in: modelContext)
                )
                
                basicsSection
                detailsSection
                DynamicOptionsSection(
                    mappings: selectedActivity?.optionMappings ?? [],
                    decodedLogDetails: $viewModel.editor.decodedLogDetails,
                    isShowingOptionSelector: $isShowingOptionSelector
                )
                
                if let activity = selectedActivity, activity.canLogDetails() {
                    specializedDetailsSection
                }
                
                
                HierarchySectionView(model: instance, editor: $viewModel.editor)
                
                OrphanLogItemConnector(
                    parent: instance,
                    activity: selectedActivity
                )

            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(selectedActivity?.name ?? "Edit Instance")
            .navigationBarTitleDisplayMode(.inline)
            .standardSheetToolbar() {
                viewModel.onDone()
                dismiss()
            }
            .dynamicOptionSelectorSheet(
                isPresented: $isShowingOptionSelector,
                mappings: selectedActivity?.optionMappings ?? [],
                decodedLogDetails: $viewModel.editor.decodedLogDetails
            )
        }
        .sheet(isPresented: $isShowingOneTimePlaceSheet) {
            OneTimePlaceSheet(placeDetails: detailsPlaceDetailsBinding)
        }
    }
    
    // MARK: - UI Sections
    
    private func headerView(_ title: String) -> some View {
        Text(title)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
    }
    
    private var basicsSection: some View {
        Section(header: headerView("Basics")) {
            NavigationLink(destination: ActivitySelectorView(
                selectedActivity: $viewModel.editor.activity
            )) {
                HStack {
                    Text("Select Activity")
                    Spacer()
                    if let activity = selectedActivity {
                        Text(activity.name)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            NavigationLink {
                MultiPersonSelectorView(selectedPersons: $viewModel.editor.persons)
            } label: {
                HStack {
                    Text("Companions")
                    Spacer()
                    Text(viewModel.editor.persons.formattedNames(emptyFallback: "None"))
                        .foregroundStyle(viewModel.editor.persons.isEmpty ? .secondary : .primary)
                        .lineLimit(1)
                }
            }
            
            TextField("Other people (not in DB)...", text: Binding(
                get: { viewModel.editor.decodedLogDetails?.peopleNotes ?? "" },
                set: { newValue in
                    var ld = viewModel.editor.decodedLogDetails ?? LogDetails()
                    ld.peopleNotes = newValue.isEmpty ? nil : newValue
                    viewModel.editor.decodedLogDetails = ld
                }
            ), axis: .vertical)
            .lineLimit(1...3)
            
            LifeContextSelectorLink(selectedContexts: $viewModel.editor.contextRids)
        }
    }
    
    private var detailsSection: some View {
        Section(header: headerView("Details")) {
            TextField("Details", text: Binding(
                get: { viewModel.editor.details ?? "" },
                set: { viewModel.editor.details = $0.isEmpty ? nil : $0 }
            ), axis: .vertical)
            .lineLimit(4...)
        }
    }
    
    @ViewBuilder
    private var specializedDetailsSection: some View {
        Group {
            if selectedActivity!.can(.log_food) {
                FoodDetailsEditView(metadata: $viewModel.editor.decodedLogDetails)
            }
            
            if selectedActivity!.can(.log_media) {
                Section(header: headerView("Media Items")) {
                    MediaDetailsEditView(metadata: $viewModel.editor.decodedLogDetails)
                }
            }
            
            if !selectedActivity!.cannot(.link_place) {
                Section(header:
                    Text("Place")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onLongPressGesture(minimumDuration: 0.4) {
                            let generator = UIImpactFeedbackGenerator(style: .medium)
                            generator.impactOccurred()
                            isShowingOneTimePlaceSheet = true
                        }
                ) {
                    if let oneTime = viewModel.editor.decodedLogDetails?.place, oneTime.isOneTimePlace {
                        Button {
                            isShowingOneTimePlaceSheet = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "mappin.and.ellipse")
                                    .foregroundStyle(.orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(oneTime.customName ?? "One-Time Place")
                                        .foregroundStyle(.primary)
                                    Text("One-time place • Tap to edit")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "pencil")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        PlaceSelectorView(
                            selectedPlace: detailsPlaceBinding,
                            linkedPlaceRid: viewModel.editor.decodedLogDetails?.place?.placeId,
                            selectedActivity: selectedActivity,
                            targetDate: viewModel.editor.timeStart
                        )
                    }
                }
            }
        }
    }
    
    private var detailsPlaceDetailsBinding: Binding<PlaceDetails?> {
        Binding<PlaceDetails?>(
            get: { viewModel.editor.decodedLogDetails?.place },
            set: { newDetails in
                if viewModel.editor.decodedLogDetails == nil {
                    viewModel.editor.decodedLogDetails = LogDetails()
                }
                viewModel.editor.decodedLogDetails?.place = newDetails
            }
        )
    }
    
    private var detailsPlaceBinding: Binding<Place?> {
        Binding<Place?>(
            get: {
                viewModel.editor.decodedLogDetails?.place?.place
            },
            set: { newPlace in
                if viewModel.editor.decodedLogDetails == nil {
                    viewModel.editor.decodedLogDetails = LogDetails()
                }
                if viewModel.editor.decodedLogDetails?.place == nil {
                    viewModel.editor.decodedLogDetails?.place = PlaceDetails()
                }
                viewModel.editor.decodedLogDetails?.place?.place = newPlace
                viewModel.editor.decodedLogDetails?.place?.placeId = newPlace?.rid
                if newPlace != nil {
                    viewModel.editor.decodedLogDetails?.place?.customName = nil
                    viewModel.editor.decodedLogDetails?.place?.cityId = nil
                    viewModel.editor.decodedLogDetails?.place?.placeTypeId = nil
                    viewModel.editor.decodedLogDetails?.place?.coordinates = nil
                }
            }
        )
    }
    
    
}


