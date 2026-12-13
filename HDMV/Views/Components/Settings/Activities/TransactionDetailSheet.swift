import SwiftUI
import HDMVCore
import SwiftData

struct TransactionDetailSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Query(FetchDescriptor<DataBankAccount>(
        predicate: #Predicate { $0.cache == true && $0.archived == false },
        sortBy: [SortDescriptor(\.name)]
    )) private var bankAccounts: [DataBankAccount]
    @Query(filter: #Predicate<DataLogOption> { $0.archived == false }) private var allOptions: [DataLogOption]
    @StateObject var viewModel: TransactionDetailSheetViewModel
    @State private var isShowingOptionSelector: Bool = false
    @State private var isShowingBankAccountsSheet: Bool = false
    
    private var selectableBankAccounts: [DataBankAccount] {
        bankAccounts.filter { $0.name.isNotUnset() }
    }
    
    private func bankAccountLabel(for account: DataBankAccount?) -> String {
        guard let account else { return "None" }
        if !selectableBankAccounts.contains(where: { $0.id == account.id }) {
            return account.cache ? account.name : "\(account.name) (Uncached)"
        }
        return account.name
    }
    
    @ViewBuilder
    private func bankAccountPicker(title: String, selection: Binding<DataBankAccount?>) -> some View {
        LabeledContent(title) {
            Menu {
                Picker(title, selection: selection) {
                    Text("None").tag(DataBankAccount?(nil))
                    if let selected = selection.wrappedValue,
                       !selectableBankAccounts.contains(where: { $0.id == selected.id }) {
                        Text(selected.cache ? selected.name : "\(selected.name) (Uncached)")
                            .tag(DataBankAccount?(selected))
                    }
                    ForEach(selectableBankAccounts) { account in
                        Text(account.name).tag(DataBankAccount?(account))
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                
                Divider()
                Button {
                    isShowingBankAccountsSheet = true
                } label: {
                    Label("Show all bank accounts", systemImage: "list.bullet")
                }
            } label: {
                let label = bankAccountLabel(for: selection.wrappedValue)
                HStack(spacing: 4) {
                    Text(label)
                        .lineLimit(1)
                        .id(label)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .foregroundStyle(.primary)
                .transaction { $0.animation = nil }
            }
        }
    }
    
    private var globalTransactionOptions: [DataLogOption] {
        allOptions.filter { $0.config?.isForTransaction == true }
    }
    
    private var isStandardCurrency: Bool {
        let cur = viewModel.editor.currency ?? "CHF"
        return cur == "CHF" || cur == "EUR"
    }
    
    private var isStandardBankCurrency: Bool {
        let cur = viewModel.editor.bankCurrency ?? "CHF"
        return cur == "CHF" || cur == "EUR"
    }
    
    let transaction: Transaction
    
    init(transaction: Transaction, modelContext: ModelContext) {
        self.transaction = transaction
        _viewModel = StateObject(wrappedValue: TransactionDetailSheetViewModel(
            model: transaction,
            modelContext: modelContext
        ))
    }
    
    // MARK: - The Magic Fix for Disappearing Decimals
    private func decimalBinding(for value: Binding<Double?>) -> Binding<String> {
        Binding(
            get: {
                if let doubleVal = value.wrappedValue {
                    return String(format: "%.2f", doubleVal)
                }
                return ""
            },
            set: { newValue in
                let sanitized = newValue.replacingOccurrences(of: ",", with: ".")
                if sanitized.isEmpty {
                    value.wrappedValue = nil
                } else if let newDouble = Double(sanitized) {
                    value.wrappedValue = newDouble
                }
            }
        )
    }
    
    var body: some View {
        NavigationStack {
            Form {
                
                // MARK: - 1. Time & Details
                Section("Basics") {
                    let txTZ = transaction.resolvedStartTimeZone(in: modelContext)
                    FullTimePicker(
                        label: "Transaction Date",
                        selection: $viewModel.editor.timeStart,
                        timeZone: txTZ
                    )
                    
                    FullTimePicker(
                        label: "Execution Date",
                        selection: $viewModel.editor.executionDate,
                        timeZone: txTZ
                    )
                    
                    TextField("Description / Notes", text: Binding(
                        get: { viewModel.editor.details ?? "" },
                        set: { viewModel.editor.details = $0.isEmpty ? nil : $0 }
                    ), axis: .vertical)
                }
                
                // MARK: - 2. Categorization & Context
                Section("Context") {
                    NavigationLink(destination: TransactionTypeSelectorView(
                        selectedType: $viewModel.editor.type
                    )) {
                        HStack {
                            Text("Category / Type")
                            Spacer()
                            if let activity = viewModel.editor.type {
                                Text(activity.name)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Required")
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                    
                    LifeContextSelectorLink(selectedContexts: $viewModel.editor.contextRids)
                    
                }
                
                // MARK: - 2.5 Log Options
                DynamicOptionsSection(
                    mappings: viewModel.editor.type?.optionMappings.filter { !$0.archived } ?? [],
                    globalOptions: globalTransactionOptions,
                    decodedLogDetails: $viewModel.editor.decodedLogDetails,
                    isShowingOptionSelector: $isShowingOptionSelector
                )
                
                // MARK: - 3. Primary Amount
                Section("Primary Amount") {
                    
                    Picker("Type", selection: $viewModel.editor.isIncome) {
                        Text("Expense").tag(false)
                        Text("Income").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .padding(.bottom, 4)
                    
                    HStack {
                        TextField("Amount", text: decimalBinding(for: $viewModel.editor.amount))
                            .keyboardType(.decimalPad)
                            .font(.headline)
                            .foregroundStyle(viewModel.editor.isIncome ? .green : .primary)
                        
                        Divider()
                        
                        Picker("Currency", selection: Binding(
                            get: { isStandardCurrency ? (viewModel.editor.currency ?? "CHF") : "Other" },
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
                            Text("Other").tag("Other")
                        }
                        .labelsHidden()
                        .frame(maxWidth: 100)
                    }
                    
                    if !isStandardCurrency {
                        HStack {
                            Text("Custom Currency:")
                                .foregroundStyle(.secondary)
                            TextField("e.g. USD", text: Binding(
                                get: { viewModel.editor.currency ?? "" },
                                set: { viewModel.editor.currency = $0.uppercased() }
                            ))
                            .textInputAutocapitalization(.characters)
                            .multilineTextAlignment(.trailing)
                        }
                    }
                    
                }
                
                // MARK: - 3.5 Accounts
                Section("Accounts") {
                    bankAccountPicker(title: "Source Account", selection: $viewModel.editor.sourceAccount)
                    bankAccountPicker(title: "Target Account", selection: $viewModel.editor.targetAccount)
                }
                
                // MARK: - 4. Advanced Accounting
                Section("Advanced Accounting") {
                    HStack {
                        Text("Real Amount")
                        Spacer()
                        TextField("0.00", text: decimalBinding(for: $viewModel.editor.realAmount))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    
                    HStack {
                        Text("My Share (Cost)")
                        Spacer()
                        TextField("0.00", text: decimalBinding(for: $viewModel.editor.myCost))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    .help("How much of this transaction actually comes out of your pocket.")
                }
                
                // MARK: - 5. Bank Clearance
                Section("Bank Reconciliation") {
                    HStack {
                        TextField("Bank Amount", text: decimalBinding(for: $viewModel.editor.bankAmount))
                            .keyboardType(.decimalPad)
                        
                        Divider()
                        
                        Picker("Bank Currency", selection: Binding(
                            get: { isStandardBankCurrency ? (viewModel.editor.bankCurrency ?? "CHF") : "Other" },
                            set: { newValue in
                                if newValue == "Other" {
                                    viewModel.editor.bankCurrency = ""
                                } else {
                                    viewModel.editor.bankCurrency = newValue
                                }
                            }
                        )) {
                            Text("CHF").tag("CHF")
                            Text("EUR").tag("EUR")
                            Text("Other").tag("Other")
                        }
                        .labelsHidden()
                        .frame(maxWidth: 100)
                    }
                    
                    if !isStandardBankCurrency {
                        HStack {
                            Text("Custom Bank Cur:")
                                .foregroundStyle(.secondary)
                            TextField("e.g. USD", text: Binding(
                                get: { viewModel.editor.bankCurrency ?? "" },
                                set: { viewModel.editor.bankCurrency = $0.uppercased() }
                            ))
                            .textInputAutocapitalization(.characters)
                            .multilineTextAlignment(.trailing)
                        }
                    }
                }
                
                HierarchySectionView(model: transaction, editor: $viewModel.editor)
            }
            .navigationTitle("Edit Transaction")
            .navigationBarTitleDisplayMode(.inline)
            .standardSheetToolbar {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                viewModel.onDone()
            }
            .dynamicOptionSelectorSheet(
                isPresented: $isShowingOptionSelector,
                mappings: viewModel.editor.type?.optionMappings.filter { !$0.archived } ?? [],
                globalOptions: globalTransactionOptions,
                decodedLogDetails: $viewModel.editor.decodedLogDetails
            )
            .sheet(isPresented: $isShowingBankAccountsSheet) {
                DataBankAccountsPage(isSheet: true)
            }
        }
    }
}
