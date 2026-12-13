//
//  PlaceholderAssigner.swift
//  HDMV
//
//  Fills missing required references with server-side "todo" placeholders so
//  incomplete logs can still be pushed, while staying flagged for review.
//

import Foundation
import SwiftData

@MainActor
enum PlaceholderAssigner {

    static let todoSlug = "todo"

    private static let pushableStatuses: [String] = [
        SyncStatus.unsynced.rawValue,
        SyncStatus.local.rawValue,
        SyncStatus.failed.rawValue
    ]

    /// Assigns the "todo" Activity to instances without an activity and the
    /// "todo" Person to interactions without people. No-op for a half whose
    /// placeholder isn't available locally (not created on server / not pulled yet).
    static func assign(in context: ModelContext) {
        var changed = false
        let statuses = pushableStatuses

        if let todoActivity = fetchTodoActivity(in: context), let todoRid = todoActivity.rid {
            let predicate = #Predicate<ActivityInstance> {
                $0.activityRid == nil && statuses.contains($0.syncStatusRaw)
            }
            let instances = (try? context.fetch(FetchDescriptor(predicate: predicate))) ?? []
            for instance in instances {
                instance.activity = todoActivity
                instance.activityRid = todoRid
                changed = true
            }
            if !instances.isEmpty {
                print("📝 PlaceholderAssigner: assigned TODO activity to \(instances.count) instance(s).")
            }
        } else {
            print("⚠️ PlaceholderAssigner: no synced '\(todoSlug)' Activity found, skipping instances.")
        }

        if let todoPerson = fetchTodoPerson(in: context), let todoRid = todoPerson.rid {
            let predicate = #Predicate<Interaction> { statuses.contains($0.syncStatusRaw) }
            let interactions = ((try? context.fetch(FetchDescriptor(predicate: predicate))) ?? [])
                .filter { $0.personRids.isEmpty }
            for interaction in interactions {
                interaction.persons = [todoPerson]
                interaction.personRids = [todoRid]
                changed = true
            }
            if !interactions.isEmpty {
                print("📝 PlaceholderAssigner: assigned TODO person to \(interactions.count) interaction(s).")
            }
        } else {
            print("⚠️ PlaceholderAssigner: no synced '\(todoSlug)' Person found, skipping interactions.")
        }

        if changed {
            do {
                try context.save()
            } catch {
                print("❌ PlaceholderAssigner: save failed: \(error)")
            }
        }
    }

    private static func fetchTodoActivity(in context: ModelContext) -> Activity? {
        let slug = todoSlug
        var descriptor = FetchDescriptor<Activity>(predicate: #Predicate { $0.slug == slug && $0.rid != nil })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private static func fetchTodoPerson(in context: ModelContext) -> Person? {
        let slug = todoSlug
        var descriptor = FetchDescriptor<Person>(predicate: #Predicate { $0.slug == slug && $0.rid != nil })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }
}

extension Activity {
    var isTodo: Bool { slug == PlaceholderAssigner.todoSlug }
}

extension Person {
    var isTodo: Bool { slug == PlaceholderAssigner.todoSlug }
}
