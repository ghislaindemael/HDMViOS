//
//  QuoteDetailSheet.swift
//  HDMV
//
//  Created by Ghislain Demael on 05.06.2026.
//

import SwiftUI
import HDMVCore
import SwiftData

struct QuoteDetailSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @StateObject var viewModel: QuoteDetailSheetViewModel
    @State private var isShowingOCRScanner: Bool = false
    
    let quote: Quote
    
    init(
        quote: Quote,
        modelContext: ModelContext
    ) {
        self.quote = quote
        _viewModel = StateObject(wrappedValue: QuoteDetailSheetViewModel(
            model: quote,
            modelContext: modelContext
        ))
    }
    
    var body: some View {
        NavigationView {
            Form {
                TimeSection(
                    editor: $viewModel.editor,
                    hideEndTime: true,
                    startTimeZone: quote.resolvedStartTimeZone(in: modelContext)
                )
                
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Quote Content")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .textCase(.uppercase)
                            Spacer()
                            Button {
                                isShowingOCRScanner = true
                            } label: {
                                Label("Snap Photo", systemImage: "camera.viewfinder")
                                    .font(.subheadline)
                                    .foregroundColor(.accentColor)
                            }
                            .buttonStyle(.borderless)
                        }
                        
                        TextField("Quote Text", text: $viewModel.editor.text, axis: .vertical)
                            .lineLimit(3...)
                    }
                    .padding(.vertical, 2)
                    
                    TextField("Situational Context", text: Binding(
                        get: { viewModel.editor.context ?? "" },
                        set: { viewModel.editor.context = $0.isEmpty ? nil : $0 }
                    ))
                    
                    TextField("Extra Notes", text: Binding(
                        get: { viewModel.editor.details ?? "" },
                        set: { viewModel.editor.details = $0.isEmpty ? nil : $0 }
                    ), axis: .vertical)
                    .lineLimit(2...)
                    
                    LifeContextSelectorLink(selectedContexts: $viewModel.editor.contextRids)
                } header: {
                    Text("Details")
                }
                
                Section("People") {
                    NavigationLink {
                        MultiPersonSelectorView(selectedPersons: $viewModel.editor.persons)
                    } label: {
                        HStack {
                            Text("Speakers")
                            Spacer()
                            Text(viewModel.editor.persons.formattedNames(emptyFallback: "None"))
                                .foregroundStyle(viewModel.editor.persons.isEmpty ? .secondary : .primary)
                                .lineLimit(1)
                        }
                    }
                    
                    TextField("Author / Speaker (not in DB)", text: Binding(
                        get: { viewModel.editor.authorString ?? "" },
                        set: { viewModel.editor.authorString = $0.isEmpty ? nil : $0 }
                    ))
                }
                
                Section("Media Source") {
                    MediaDetailsEditView(metadata: $viewModel.editor.decodedLogDetails)
                }
                
                HierarchySectionView(model: quote, editor: $viewModel.editor)
            }
            .navigationTitle("Edit Quote")
            .navigationBarTitleDisplayMode(.inline)
            .standardSheetToolbar {
                viewModel.onDone()
                dismiss()
            }
            .sheet(isPresented: $isShowingOCRScanner) {
                QuoteOCRScannerSheet(
                    existingQuoteText: viewModel.editor.text,
                    onQuoteExtracted: { scannedQuote in
                        viewModel.editor.text = scannedQuote
                    }
                )
            }
        }
    }
}
