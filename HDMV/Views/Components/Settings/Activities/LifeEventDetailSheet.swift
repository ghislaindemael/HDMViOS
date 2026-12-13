//
//  LifeEventDetailSheet.swift
//  HDMV
//
//  Created by Ghislain Demael on 28.10.2025.
//

import SwiftUI
import HDMVCore
import SwiftData

struct LifeEventDetailSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @StateObject var viewModel: LifeEventDetailSheetViewModel
    @State private var isShowingOptionSelector: Bool = false
    
    private var typeOptionMappings: [DataLogOptionMapping] {
        viewModel.editor.type?.optionMappings.filter { !$0.archived } ?? []
    }
    
    let lifeEvent: LifeEvent
    
    init(
        lifeEvent: LifeEvent,
        modelContext: ModelContext
    ) {
        self.lifeEvent = lifeEvent
        _viewModel = StateObject(wrappedValue: LifeEventDetailSheetViewModel(
            model: lifeEvent,
            modelContext: modelContext
        ))
    }
    
    var body: some View {
        NavigationView {
            Form {
                
                TimeSection(
                    editor: $viewModel.editor,
                    startTimeZone: lifeEvent.resolvedStartTimeZone(in: modelContext),
                    endTimeZone: lifeEvent.resolvedEndTimeZone(in: modelContext)
                )
                detailsSection
                
                HierarchySectionView(model: lifeEvent, editor: $viewModel.editor)

            }
            .navigationTitle("Edit Life Event")
            .navigationBarTitleDisplayMode(.inline)
            .standardSheetToolbar() {
                viewModel.onDone()
                dismiss()
            }
            .dynamicOptionSelectorSheet(
                isPresented: $isShowingOptionSelector,
                mappings: typeOptionMappings,
                decodedLogDetails: $viewModel.editor.log_details
            )
        }
    }
    
    @Query(sort: \LifeEventType.name) private var lifeEventTypes: [LifeEventType]
    
    // MARK: - UI Sections
    
    private var detailsSection: some View {
        Group {
            DynamicOptionsSection(
                mappings: typeOptionMappings,
                decodedLogDetails: $viewModel.editor.log_details,
                isShowingOptionSelector: $isShowingOptionSelector
            )
            
            Section("Details") {
                NavigationLink(destination: LifeEventTypeSelectorView(selectedType: $viewModel.editor.type)) {
                    HStack {
                        Text("Type")
                        Spacer()
                        if let type = viewModel.editor.type {
                            Text(type.label)
                                .foregroundColor(.primary)
                        } else {
                            Text("Select Type")
                                .foregroundColor(.secondary)
                        }
                    }
                }
            
            LifeContextSelectorLink(selectedContexts: $viewModel.editor.contextRids)
            TextEditor(text: Binding(
                get: { viewModel.editor.details ?? "" },
                set: { viewModel.editor.details = $0.isEmpty ? nil : $0 }
            ))
            .lineLimit(3...)
            }
        }
    }
    
}


