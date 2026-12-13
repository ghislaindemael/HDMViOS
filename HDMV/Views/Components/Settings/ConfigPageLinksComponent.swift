//
//  ConfigPageLinksComponent.swift
//  HDMV
//
//  Created by Ghislain Demael on 19.06.2025.
//

import SwiftUI
import HDMVCore
import SwiftData

struct ConfigPageLink {
    let title: String
    let destination: AnyView
}


struct ConfigPageLinksComponent: View {
    
    @Environment(\.modelContext) private var modelContext
    @ObservedObject private var settings = SettingsStore.shared
    @State private var isExpanded: Bool = false
    @State private var isSyncingCatalogues: Bool = false
    
    private let configPages: [ConfigPageLink] = [
        ConfigPageLink(title: "Life Contexts", destination: AnyView(LifeContextsPage())),
        ConfigPageLink(title: "Activities", destination: AnyView(ActivitiesPage())),
        ConfigPageLink(title: "Log Options", destination: AnyView(DataLogOptionsPage())),
        ConfigPageLink(title: "Food Items", destination: AnyView(DataFoodItemsPage())),
        ConfigPageLink(title: "Food Options", destination: AnyView(DataFoodOptionsPage())),
        ConfigPageLink(title: "Food Recipes", destination: AnyView(DataFoodRecipesPage())),
        ConfigPageLink(title: "Countries", destination: AnyView(CountriesPage())),
        ConfigPageLink(title: "Cities", destination: AnyView(CitiesPage())),
        ConfigPageLink(title: "Paths", destination: AnyView(PathsPage())),
        ConfigPageLink(title: "Places", destination: AnyView(PlacesPage())),
        ConfigPageLink(title: "Place Types", destination: AnyView(PlaceTypesPage())),
        ConfigPageLink(title: "People", destination: AnyView(PeoplePage())),
        ConfigPageLink(title: "Media Items", destination: AnyView(DataMediaItemsPage())),
        ConfigPageLink(title: "Vehicle", destination: AnyView(VehiclesPage())),
        ConfigPageLink(title: "Transaction Types", destination: AnyView(TransactionTypesPage())),
        ConfigPageLink(title: "Life Event Types", destination: AnyView(LifeEventTypesPage())),
        ConfigPageLink(title: "Bank Accounts", destination: AnyView(DataBankAccountsPage())),
        ConfigPageLink(title: "Transit Lines", destination: AnyView(TransitLinesPage()))
    ]
    
    init(expanded: Bool = false) {
        _isExpanded = State(initialValue: expanded)
    }

    var body: some View {
        DisclosureGroup("Configuration", isExpanded: $isExpanded) {
            VStack(spacing: 4) {
                Button {
                    Task {
                        isSyncingCatalogues = true
                        do {
                            let syncer = CatalogueMasterSyncer(modelContext: modelContext)
                            try await syncer.pullAllCatalogues()
                            ToastManager.shared.showToast(message: "Catalogues Synced", systemImage: "checkmark.icloud.fill", color: .green)
                        } catch {
                            print("❌ Failed to sync catalogues: \(error)")
                            ToastManager.shared.showToast(message: "Sync Failed", systemImage: "xmark.icloud", color: .red)
                        }
                        isSyncingCatalogues = false
                    }
                } label: {
                    HStack {
                        Image(systemName: "icloud.and.arrow.down")
                        Text(isSyncingCatalogues ? "Syncing Catalogues..." : "Download Full Catalogue")
                        Spacer()
                        if isSyncingCatalogues {
                            ProgressView()
                        }
                    }
                    .foregroundColor(.blue)
                    .padding(.vertical, 8)
                }
                
                Divider()
                
                ForEach(configPages.indices, id: \.self) { index in
                    let page = configPages[index]
                    
                    NavigationLink {
                        page.destination
                    } label: {
                        HStack {
                            Text(page.title)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    
                    if index < configPages.count - 1 {
                        Divider()
                    }
                }
            }
            .padding(.top, 8)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.blue, lineWidth: 1)
        )
    }
    
}


#Preview {
    NavigationStack {
        VStack {
            ConfigPageLinksComponent(expanded: true)
            Spacer()
        }
        .padding()
    }
    .modelContainer(for: [Vehicle.self])
}
