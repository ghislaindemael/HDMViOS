//
//  InteractionDetailSheet.swift
//  HDMV
//
//  Created by Ghislain Demael on 29.06.2025.
//

import SwiftUI
import HDMVCore
import SwiftData

struct InteractionDetailSheet: View {
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: InteractionDetailSheetViewModel
    @State private var isShowingOptionSelector: Bool = false
    
    @Query(filter: #Predicate<DataLogOption> { $0.archived == false }) 
    private var allOptions: [DataLogOption]
    
    private var globalInteractionOptions: [DataLogOption] {
        allOptions.filter { $0.config?.isForInteraction == true }
    }
    
    let interaction: Interaction
    
    init(interaction: Interaction, modelContext: ModelContext) {
        self.interaction = interaction
        _viewModel = StateObject(wrappedValue: InteractionDetailSheetViewModel(
            model: interaction,
            modelContext: modelContext
        ))
    }
    
    var body: some View {
        NavigationStack {
            Form {
                basicsSection
                detailsSection
                
                HierarchySectionView(model: interaction, editor: $viewModel.editor)
            }
            .navigationTitle("Edit Interaction")
            .navigationBarTitleDisplayMode(.inline)
            .standardSheetToolbar(onDone: {
                viewModel.onDone()
                dismiss()
            })
            .dynamicOptionSelectorSheet(
                isPresented: $isShowingOptionSelector,
                mappings: [],
                globalOptions: globalInteractionOptions,
                decodedLogDetails: $viewModel.editor.log_details
            )
        }
    }
    
    // MARK: - UI Sections
    
    private var basicsSection: some View {
        Section("Basics") {
            
            NavigationLink {
                MultiPersonSelectorView(selectedPersons: $viewModel.editor.persons)
            } label: {
                HStack {
                    Text("People")
                    Spacer()
                    Text(viewModel.editor.persons.formattedNames())
                        .foregroundStyle((viewModel.editor.persons.isEmpty || viewModel.editor.persons.contains(where: { $0.isTodo })) ? .red : .secondary)
                        .lineLimit(1)
                }
            }
            
            TextField("Other people (not in DB)...", text: Binding(
                get: { viewModel.editor.log_details?.peopleNotes ?? "" },
                set: { newValue in
                    var ld = viewModel.editor.log_details ?? LogDetails()
                    ld.peopleNotes = newValue.isEmpty ? nil : newValue
                    viewModel.editor.log_details = ld
                }
            ), axis: .vertical)
            .lineLimit(1...3)
            
            LifeContextSelectorLink(selectedContexts: $viewModel.editor.contextRids)
            
            FullTimePicker(
                label: "Start Time",
                selection: $viewModel.editor.time_start,
                timeZone: interaction.resolvedStartTimeZone(in: modelContext)
            )
            FullTimePicker(
                label: "End Time",
                selection: $viewModel.editor.time_end,
                minimumDate: viewModel.editor.time_start,
                timeZone: interaction.resolvedEndTimeZone(in: modelContext)
            )
            
        }
    }
    
    private var detailsSection: some View {
        Group {
            DynamicOptionsSection(
                mappings: [],
                globalOptions: globalInteractionOptions,
                decodedLogDetails: $viewModel.editor.log_details,
                isShowingOptionSelector: $isShowingOptionSelector
            )
            
            Section("Details") {
                Toggle("Timed", isOn: $viewModel.editor.timed)
            
            Slider(
                value: Binding(
                    get: { Double(viewModel.editor.percentage ?? 100) },
                    set: { viewModel.editor.percentage = Int($0) }
                ),
                in: 0...100,
                step: 1
            )
            TextEditor(text: Binding(
                get: { viewModel.editor.details ?? "" },
                set: { viewModel.editor.details = $0.isEmpty ? nil : $0 }
            ))
            .frame(height: 80)
            .lineLimit(3...)
            }
        }
    }
}
