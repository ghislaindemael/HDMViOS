import SwiftUI
import HDMVCore

struct DataBankAccountsPage: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = DataBankAccountsPageViewModel()
    
    var isSheet: Bool = false
    
    @State private var accountToEdit: DataBankAccount?
    @State private var searchText: String = ""
    
    private var searchQuery: CatalogueSearchQuery {
        CatalogueSearchQuery(searchText)
    }
    
    private var unsetAccounts: [DataBankAccount] {
        viewModel.accounts.filter { $0.name.isUnset() }
    }
    
    private var validAccounts: [DataBankAccount] {
        if searchQuery.isActive {
            return viewModel.accounts.filter { account in
                account.name.isNotUnset() && searchQuery.matches(cache: account.cache) { query in
                    account.name.localizedCaseInsensitiveContains(query) ||
                    account.currency.localizedCaseInsensitiveContains(query) ||
                    account.accountTypeRaw.localizedCaseInsensitiveContains(query) ||
                    (account.institution?.localizedCaseInsensitiveContains(query) ?? false)
                }
            }
        }
        return viewModel.accounts.filter { $0.name.isNotUnset() }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                if !unsetAccounts.isEmpty && !searchQuery.isActive {
                    Section("Needs Configuration / Unset") {
                        ForEach(unsetAccounts) { account in
                            accountRow(account)
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                viewModel.deleteAccount(unsetAccounts[index])
                            }
                        }
                    }
                }
                
                if !validAccounts.isEmpty {
                    Section(!searchQuery.isActive ? "Bank Accounts" : "Search Results") {
                        ForEach(validAccounts) { account in
                            accountRow(account)
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                viewModel.deleteAccount(validAccounts[index])
                            }
                        }
                    }
                } else if searchQuery.isActive {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .navigationTitle("Bank Accounts")
            .catalogueSearchable(text: $searchText, prompt: "Search Bank Accounts")
            .simpleLogToolbar(
                refreshAction: { await viewModel.refreshFromServer() },
                syncAction: { await viewModel.uploadLocalChanges() },
                onAdd: { viewModel.createAccount() },
                fetchArchivedAction: { await viewModel.fetchArchivedFromServer() },
                purgeArchivedAction: { viewModel.purgeArchivedFromCache() }
            )
            .toolbar {
                if isSheet {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
            .onAppear {
                viewModel.setup(modelContext: modelContext)
            }
            .sheet(item: $accountToEdit, onDismiss: {
                viewModel.fetchFromCache()
            }) { account in
                DataBankAccountDetailSheet(account: account, modelContext: modelContext)
            }
            .syncingOverlay(viewModel.isLoading)
        }
    }
    
    @ViewBuilder
    private func accountRow(_ account: DataBankAccount) -> some View {
        Button {
            accountToEdit = account
        } label: {
            DataBankAccountRowView(account: account) { acc in
                withAnimation(.snappy) {
                    viewModel.updateModel(acc) { $0.cache.toggle() }
                }
            }
        }
        .buttonStyle(.plain)
    }
}
