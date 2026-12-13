//
//  Tab.swift
//  HDMV
//
//  Created by Ghislain Demael on 28.09.2025.
//

import SwiftUI
import HDMVCore

/// An enum representing the main tabs of the app for type-safe navigation.
enum Tab: CaseIterable {
    case home
    case interactions
    case activities
    case agenda
    case settings
    case transactions
    case tasks
    case test
    
    var title: String {
        switch self {
            case .home: return "Home"
            case .interactions: return "Interactions"
            case .activities: return "Activities"
            case .agenda: return "Agenda"
            case .settings: return "Settings"
            case .transactions: return "Finances"
            case .tasks: return "Tasks"
            case .test: return "Test"
        }
    }
    
    var icon: String {
        switch self {
            case .home: return "house.fill"
            case .interactions: return "person.2.fill"
            case .activities: return "flowchart.fill"
            case .agenda: return "calendar.and.person"
            case .settings: return "gearshape.fill"
            case .transactions: return "banknote.fill"
            case .tasks: return "checklist"
            case .test: return "testtube.2"
        }
    }
    
    @ViewBuilder
    var page: some View {
        switch self {
            case .home:
                HomePage()
            case .interactions:
                MyInteractionsPage()
            case .activities:
                MyActivitiesPage()
            case .agenda:
                MyAgendaPage()
            case .settings:
                SettingsPage()
            case .transactions: MyTransactionsPage()
            case .tasks: MyTasksPage()
            case .test:
                TestPage()
        }
    }
}
