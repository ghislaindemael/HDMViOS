//
//  HDMVApp.swift
//  HDMV
//
//  Created by Ghislain Demael on 08.06.2025.
//

import SwiftUI
import HDMVCore
import SwiftData
import UIKit

@main
struct HDMVApp: App {
    static var sharedModelContainer: ModelContainer = {
        let schema = HDMVSchema.schema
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
        SyncEventBus.sink = ToastManager.shared
        AutoPushService.shared.backgroundTaskRunner = { name, work in
            var backgroundTaskId: UIBackgroundTaskIdentifier = .invalid
            backgroundTaskId = UIApplication.shared.beginBackgroundTask(withName: name) {
                if backgroundTaskId != .invalid {
                    UIApplication.shared.endBackgroundTask(backgroundTaskId)
                    backgroundTaskId = .invalid
                }
            }
            defer {
                if backgroundTaskId != .invalid {
                    UIApplication.shared.endBackgroundTask(backgroundTaskId)
                }
            }
            await work()
        }
        Trip.onOngoingTripCreated = { context in
            await TripLiveActivityService.shared.syncWithOngoingTrip(in: context)
        }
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
                            WaterNotificationService.shared.configure(modelContainer: HDMVApp.sharedModelContainer)
                            Task {
                                await AutoPushService.shared.triggerAutoRefresh(reason: "app launch", force: true)
                                await WaterNotificationService.shared.rescheduleFromStore()
                            }
                        }
                        .onOpenURL { url in
                            vaultService.handleIncomingURL(url)
                        }
                        .sheet(isPresented: $vaultService.isShowingVaultLinker, onDismiss: {
                            vaultService.cleanupFile(ifNoSheetPresented: true)
                        }) {
                            if let fileURL = vaultService.incomingFileURL {
                                VaultLinkerSheet(fileURL: fileURL)
                            }
                        }
                        .sheet(isPresented: $vaultService.isShowingGPXImporter, onDismiss: {
                            vaultService.cleanupFile(ifNoSheetPresented: true)
                        }) {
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
                    await AutoPushService.shared.triggerAutoRefresh(reason: "active")
                    await WaterNotificationService.shared.rescheduleFromStore()
                    await TripLiveActivityService.shared.syncWithOngoingTrip(
                        in: HDMVApp.sharedModelContainer.mainContext
                    )
                }
            }
        }
        
    }
}
