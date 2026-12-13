//
//  HDMVApp.swift
//  HDMV
//
//  Created by Ghislain Demael on 08.06.2025.
//

import SwiftUI
import SwiftData

@main
struct HDMVApp: App {
    static var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Activity.self,
            ActivityInstance.self,
            AgendaEntry.self,
            Country.self,
            City.self,
            LifeEvent.self,
            Path.self,
            Place.self,
            PlaceType.self,
            Person.self,
            Interaction.self,
            Trip.self,
            Vehicle.self,
            Transaction.self,
            TransactionType.self,
            VaultTask.self,
            LifeContext.self,
            DataMediaItem.self,
            Quote.self,
            DataLogOption.self,
            DataLogOptionMapping.self,
            DataFoodItem.self,
            DataFoodOption.self,
            DataFoodOptionMapping.self,
            DataFoodRecipe.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()
    
    @Environment(\.scenePhase) private var scenePhase
    @StateObject var settings = SettingsStore.shared
    @StateObject var appNavigator = AppNavigator.shared
    @StateObject private var vaultService = VaultImportService.shared

    init() {
        TripLiveActivityCoordinator.shared.onStopTrip = {
            await TripLiveActivityService.shared.stopOngoingTrip(in: HDMVApp.sharedModelContainer)
        }
    }

    var body: some Scene {
        WindowGroup {
                    AppView()
                        .withGlobalToasts()
                        .task {
                            await TripLiveActivityService.shared.syncWithOngoingTrip(
                                in: HDMVApp.sharedModelContainer.mainContext
                            )
                        }
                        .onAppear {
                            AutoPushService.shared.configure(modelContainer: HDMVApp.sharedModelContainer)
                            Task {
                                await AutoPushService.shared.triggerAutoPush(reason: "app launch")
                            }
                        }
                        .onOpenURL { url in
                            vaultService.handleIncomingURL(url)
                        }
                        .sheet(isPresented: $vaultService.isShowingVaultLinker) {
                            if let fileURL = vaultService.incomingFileURL {
                                VaultLinkerSheet(fileURL: fileURL)
                            }
                        }
                        .sheet(isPresented: $vaultService.isShowingGPXImporter) {
                            if let fileURL = vaultService.incomingFileURL {
                                GPXImportSheet(fileURL: fileURL)
                            }
                        }
                }
        .modelContainer(HDMVApp.sharedModelContainer)
        .environmentObject(settings)
        .environmentObject(appNavigator)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                Task {
                    await AutoPushService.shared.triggerAutoPush(reason: "background")
                }
            } else if newPhase == .active {
                Task {
                    await TripLiveActivityService.shared.syncWithOngoingTrip(
                        in: HDMVApp.sharedModelContainer.mainContext
                    )
                    await AutoPushService.shared.triggerAutoPush(reason: "active")
                }
            }
        }
        
    }
}
