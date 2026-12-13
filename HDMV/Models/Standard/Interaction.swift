//
//  Interaction.swift
//  HDMV
//
//  Created by Ghislain Demael on 28.06.2025.
//

import Foundation
import SwiftData

// MARK: - SwiftData Model
@Model
final class Interaction: LogModel {
    
    @Attribute(.unique) var rid: Int?
    var timeStart: Date
    var timeEnd: Date?
    var timed: Bool = true
    var percentage: Int = 100
    var inPerson: Bool = true
    
    var personRids: [Int] = []
    
    var parentInstanceRid: Int?
    var parentTripRid: Int?
    var contextRids: [Int] = []
    
    var details: String?
    
    var log_details: Data?
    
    var decodedLogDetails: LogDetails? {
        get {
            guard let data = log_details else { return nil }
            return try? JSONDecoder().decode(LogDetails.self, from: data)
        }
        set {
            var details = newValue
            details?.cleanEmptyOptions()
            log_details = try? JSONEncoder().encode(details)
        }
    }
    
    @Attribute var syncStatusRaw: String = SyncStatus.undef.rawValue
    
    typealias DTO = InteractionDTO
    typealias Payload = InteractionPayload
    typealias Editor = InteractionEditor
    
    // MARK: Relationships
    
    @Relationship(deleteRule: .nullify)
    var persons: [Person] = []
    
    @Relationship(deleteRule: .nullify)
    var parentInstance: ActivityInstance?
    
    @Relationship(deleteRule: .nullify)
    var parentTrip: Trip?
    
    // MARK: Init
    
    init(
        rid: Int? = nil,
        timeStart: Date = .now,
        timeEnd: Date? = nil,
        timed: Bool = true,
        percentage: Int = 100,
        parentInstance: ActivityInstance? = nil,
        persons: [Person] = [],
        in_person: Bool = true,
        contextRids: [Int] = [],
        details: String? = nil,
        syncStatus: SyncStatus = .unsynced
    ) {
        self.rid = rid
        self.timeStart = timeStart
        self.timeEnd = timeEnd
        self.timed = timed
        self.percentage = percentage
        self.persons = persons
        self.personRids = persons.compactMap { $0.rid } // Auto-fill RIDs
        self.inPerson = in_person
        self.parentInstance = parentInstance
        self.contextRids = contextRids
        self.details = details
        self.syncStatus = syncStatus
    }
    
    convenience init(fromDto dto: InteractionDTO) {
        self.init()
        
        self.rid = dto.id
        self.timeStart = dto.time_start
        self.timeEnd = dto.time_end
        self.percentage = dto.percentage ?? 100
        self.timed = dto.timed
        self.personRids = dto.person_ids
        self.inPerson = dto.in_person
        self.details = dto.details
        self.parentInstanceRid = dto.parent_instance_id
        self.parentTripRid = dto.parent_trip_id
        self.contextRids = dto.context_ids ?? []
        self.decodedLogDetails = dto.log_details
        self.syncStatus = .synced
    }
    
    func update(fromDto dto: InteractionDTO) {
        self.timeStart = dto.time_start
        self.timeEnd = dto.time_end
        self.timed = dto.timed
        self.percentage = dto.percentage ?? 100
        
        self.parentInstanceRid = dto.parent_instance_id
        self.parentTripRid = dto.parent_trip_id
        self.personRids = dto.person_ids
        self.inPerson = dto.in_person
        self.contextRids = dto.context_ids ?? []
        self.details = dto.details
        self.decodedLogDetails = dto.log_details
        
        let currentRids = Set(self.persons.compactMap { $0.rid })
        let newRids = Set(dto.person_ids)
        if currentRids != newRids {
            self.persons = []
        }
        
        if self.parentInstance?.rid != self.parentInstanceRid { self.parentInstance = nil }
    }
    
    // MARK: - Computed properties
    
    var isStandalone: Bool {
        parentInstance == nil
    }
    
    /// Checks if the interaction is valid for syncing.
    func isValid() -> Bool {
        guard !self.personRids.isEmpty else { return false }
        return true
    }
}

// MARK: - DTOs for Network

struct InteractionDTO: Codable, Identifiable, Sendable {
    var id: Int
    var time_start: Date
    var time_end: Date?
    var timed: Bool
    var percentage: Int?
    var person_ids: [Int]
    var in_person: Bool
    var parent_instance_id: Int?
    let parent_trip_id: Int?
    let context_ids: [Int]?
    var details: String?
    var log_details: LogDetails?
}


struct InteractionPayload: Codable, InitializableWithModel {
    
    typealias Model = Interaction
    
    var time_start: Date?
    var time_end: Date?
    var timed: Bool
    var percentage: Int
    var person_ids: [Int]
    var in_person: Bool
    @ExplicitNull var parent_instance_id: Int?
    @ExplicitNull var parent_trip_id: Int?
    var context_ids: [Int]
    var details: String?
    var log_details: LogDetails?
    
    init?(from interaction: Interaction) {
        guard interaction.isValid() else {
            print("-> Interaction \(interaction.id) is invalid.")
            return nil
        }
        self.time_start = interaction.timeStart
        self.time_end = interaction.timeEnd
        self.parent_instance_id = interaction.parentInstance?.rid ?? interaction.parentInstanceRid
        self.parent_trip_id = interaction.parentTrip?.rid ?? interaction.parentTripRid
        self.person_ids = interaction.personRids
        self.timed = interaction.timed
        self.in_person = interaction.inPerson
        self.context_ids = interaction.contextRids
        self.details = interaction.details
        self.percentage = interaction.percentage
        
        if var details = interaction.decodedLogDetails {
            details.removeFields()
            self.log_details = details
        } else {
            self.log_details = nil
        }
    }
}

// MARK: - Editor

struct InteractionEditor: EditorProtocol, LinkedParent {
    
    var time_start: Date
    var time_end: Date?
    var timed: Bool
    var percentage: Int?
    var personRids: [Int] = []
    var persons: [Person] = []
    var in_person: Bool
    var parentInstanceRid: Int?
    var parentInstance: ActivityInstance?
    var parentTripRid: Int?
    var parentTrip: Trip?
    var contextRids: [Int] = []
    var details: String?
    var log_details: LogDetails?
    
    typealias Model = Interaction
    
    // MARK: - Derived flags
    
    var isPersonArchived: Bool {
        persons.isEmpty && !personRids.isEmpty
    }
    
    var hasParent: Bool {
        parentInstance != nil || parentInstanceRid != nil
    }
    
    // MARK: - Init from model
    
    init(from interaction: Interaction) {
        self.time_start = interaction.timeStart
        self.time_end = interaction.timeEnd
        self.timed = interaction.timed
        self.percentage = interaction.percentage
        self.in_person = interaction.inPerson
        self.persons = interaction.persons
        self.personRids = interaction.personRids
        self.parentInstance = interaction.parentInstance
        self.parentInstanceRid = interaction.parentInstanceRid
        self.parentTrip = interaction.parentTrip
        self.parentTripRid = interaction.parentTripRid
        self.contextRids = interaction.contextRids
        self.details = interaction.details
        self.log_details = interaction.decodedLogDetails
    }
    
    // MARK: - Apply back to model
    
    func apply(to interaction: Interaction) {
        interaction.timeStart = self.time_start
        interaction.timeEnd = self.time_end
        interaction.timed = self.timed
        interaction.percentage = self.percentage ?? 100
        interaction.persons = self.persons
        interaction.personRids = self.persons.compactMap { $0.rid }
        interaction.inPerson = self.in_person
        interaction.parentInstance = self.parentInstance
        interaction.parentInstanceRid = self.parentInstance?.rid ?? self.parentInstanceRid
        interaction.parentTrip = self.parentTrip
        interaction.parentTripRid = self.parentTrip?.rid ?? self.parentTripRid
        interaction.contextRids = self.contextRids
        interaction.details = self.details
        interaction.decodedLogDetails = self.log_details
        
        interaction.markAsModified()
    }
}

extension Interaction {
    static func fetchTodoPerson(in context: ModelContext) -> Person? {
        let todoSlug = "todo"
        let predicate = #Predicate<Person> { $0.slug == todoSlug }
        let descriptor = FetchDescriptor<Person>(predicate: predicate)
        if let exact = try? context.fetch(descriptor).first {
            return exact
        }
        return (try? context.fetch(FetchDescriptor<Person>()))?.first {
            $0.slug.lowercased() == "todo" || $0.name.lowercased() == "todo"
        }
    }
    
    @discardableResult
    static func create(in context: ModelContext, date: Date) -> Interaction {
        let smartDate = date.smartCreationTime
        let isOngoing = abs(smartDate.timeIntervalSinceNow) < 60
        let defaultPersons = fetchTodoPerson(in: context).map { [$0] } ?? []
        
        let newInteraction = Interaction(
            timeStart: smartDate,
            timeEnd: isOngoing ? nil : smartDate.addingTimeInterval(3600),
            persons: defaultPersons
        )
        
        context.insert(newInteraction)
        try? context.save()
        return newInteraction
    }
    
    @discardableResult
    static func create(in context: ModelContext, parent: ActivityInstance) -> Interaction {
        // Inherits parent's intelligent dates logic if applicable, or uses parent's start
        let smartDate = parent.timeStart
        let defaultPersons = fetchTodoPerson(in: context).map { [$0] } ?? []
        let newInteraction = Interaction(
            timeStart: smartDate,
            parentInstance: parent,
            persons: defaultPersons
        )
        context.insert(newInteraction)
        try? context.save()
        return newInteraction
    }
}
