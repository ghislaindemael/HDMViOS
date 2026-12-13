//
//  DataBankAccountDetailSheet.swift
//  HDMV
//

import SwiftUI
import HDMVCore
import SwiftData

struct DataBankAccountDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: DataBankAccountDetailSheetViewModel
    
    let account: DataBankAccount
    
    private static let standardTypes: [(slug: String, label: String)] = [
        ("checking", "Checking"),
        ("savings", "Savings"),
        ("credit_card", "Credit Card"),
        ("cash", "Cash"),
        ("investment", "Investment"),
        ("other", "Other")
    ]
    
    private var isStandardCurrency: Bool {
        let cur = viewModel.editor.currency
        return cur == "CHF" || cur == "EUR" || cur == "USD"
    }
    
    private var isStandardType: Bool {
        Self.standardTypes.contains(where: { $0.slug == viewModel.editor.accountTypeRaw })
    }
    
    init(account: DataBankAccount, modelContext: ModelContext) {
        self.account = account
        _viewModel = StateObject(wrappedValue: DataBankAccountDetailSheetViewModel(
            model: account,
            modelContext: modelContext
        ))
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Basics") {
                    TextField("Account Name", text: $viewModel.editor.name)
                    
                    TextField("Institution (optional)", text: Binding(
                        get: { viewModel.editor.institution ?? "" },
                        set: { viewModel.editor.institution = $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
                    ))
                }
                
                Section("Details") {
                    Picker("Type", selection: $viewModel.editor.accountTypeRaw) {
                        if !isStandardType && !viewModel.editor.accountTypeRaw.isEmpty {
                            Text(viewModel.editor.accountTypeRaw).tag(viewModel.editor.accountTypeRaw)
                        }
                        ForEach(Self.standardTypes, id: \.slug) { item in
                            Text(item.label).tag(item.slug)
                        }
                    }
                    
                    Picker("Currency", selection: Binding(
                        get: { isStandardCurrency ? viewModel.editor.currency : "Other" },
                        set: { newValue in
                            if newValue == "Other" {
                                viewModel.editor.currency = ""
                            } else {
                                viewModel.editor.currency = newValue
                            }
                        }
                    )) {
                        Text("CHF").tag("CHF")
                        Text("EUR").tag("EUR")
                        Text("USD").tag("USD")
                        Text("Other").tag("Other")
                    }
                    
                    if !isStandardCurrency {
                        HStack {
                            Text("Custom Currency")
                                .foregroundStyle(.secondary)
                            TextField("e.g. GBP", text: Binding(
                                get: { viewModel.editor.currency },
                                set: { viewModel.editor.currency = $0.uppercased() }
                            ))
                            .textInputAutocapitalization(.characters)
                            .multilineTextAlignment(.trailing)
                        }
                    }
                }
                
                UsageSectionView(
                    isCached: $viewModel.editor.cache,
                    isArchived: $viewModel.editor.archived
                )
            }
            .navigationTitle(account.name.isUnset() ? "New Bank Account" : "Edit Bank Account")
            .navigationBarTitleDisplayMode(.inline)
            .standardSheetToolbar {
                viewModel.onDone()
                dismiss()
            }
        }
    }
}
