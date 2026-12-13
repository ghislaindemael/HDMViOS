//
//  Activity.swift
//  HDMV
//
//  Created by Ghislain Demael on 31.07.2025.
//

import Foundation
import SwiftData
import SwiftUI

@Model
final class Activity: Identifiable, Hashable, CatalogueModel, Capable {
    
    @Attribute(.unique) var rid: Int?
    var name: String
    @Attribute(.unique) var slug: String
    var parentRid: Int?
    var parent: Activity? {
        didSet {
            parentRid = parent?.rid
        }
    }
    @Relationship(deleteRule: .nullify, inverse: \Activity.parent)
    var children: [Activity] = []
    
    @Relationship(deleteRule: .cascade, inverse: \DataLogOptionMapping.activity)
    var optionMappings: [DataLogOptionMapping] = []
    
    var icon: String?
    var allowedCapabilities: [ActivityCapability] = []
    var requiredCapabilities: [ActivityCapability] = []
    var disallowedCapabilities: [ActivityCapability] = []
    var allowedPlaceRids: [Int] = []
    var allowedPlaceTypeRids: [Int] = []
    var selectable: Bool = true
    var cache: Bool = true
    var archived: Bool = false
    @Attribute var syncStatusRaw: String = SyncStatus.undef.rawValue
    
    typealias Payload = ActivityPayload
    typealias DTO = ActivityDTO
    typealias Editor = ActivityEditor
    
    init(
        rid: Int? = nil,
        name: String = "Unset",
        slug: String = "unset",
        parentRid: Int? = nil,
        icon: String? = nil,
        allowedCapabilities: [ActivityCapability] = [],
        requiredCapabilities: [ActivityCapability] = [],
        disallowedCapabilities: [ActivityCapability] = [],
        allowedPlaceRids: [Int] = [],
        allowedPlaceTypeRids: [Int] = [],
        cache: Bool = true,
        archived: Bool = false,
        syncStatus: SyncStatus = .unsynced
    ) {
        self.rid = rid
        self.name = name
        self.slug = slug
        self.parentRid = parentRid
        self.icon = icon
        self.allowedCapabilities = allowedCapabilities
        self.requiredCapabilities = requiredCapabilities
        self.disallowedCapabilities = disallowedCapabilities
        self.allowedPlaceRids = allowedPlaceRids
        self.allowedPlaceTypeRids = allowedPlaceTypeRids
        self.cache = cache
        self.archived = archived
        self.syncStatus = syncStatus
    }
    
    enum CodingKeys: String, CodingKey {
        case id, name, slug, cache, archived, parent_id, icon, type, selectable
        case allowedCapabilities = "allowed_capabilities"
        case requiredCapabilities = "required_capabilities"
        case disallowedCapabilities = "disallowed_capabilities"
        case allowedPlaceRids = "allowed_place_ids"
        case allowedPlaceTypeRids = "allowed_place_type_ids"
    }
    
    convenience init(fromDto dto: ActivityDTO) {
        self.init()
        self.rid = dto.id
        self.name = dto.name
        self.slug = dto.slug
        self.parentRid = dto.parent_id
        self.icon = dto.icon
        self.selectable = dto.selectable
        self.archived = dto.archived
        self.syncStatus = SyncStatus.synced
        
        self.allowedCapabilities = dto.allowed_capabilities?.compactMap { ActivityCapability(rawValue: $0) } ?? []
        self.requiredCapabilities = dto.required_capabilities?.compactMap { ActivityCapability(rawValue: $0) } ?? []
        self.disallowedCapabilities = dto.disallowed_capabilities?.compactMap { ActivityCapability(rawValue: $0) } ?? []
        self.allowedPlaceRids = dto.allowed_place_ids ?? []
        self.allowedPlaceTypeRids = dto.allowed_place_type_ids ?? []
    }
    
    // MARK: - Activity Tree
    
    static func fetchActivityTree(from context: ModelContext) -> [Activity] {
        let predicate = #Predicate<Activity> { $0.parent == nil }
        let sortDescriptor = SortDescriptor(\Activity.name)
        let descriptor = FetchDescriptor<Activity>(predicate: predicate, sortBy: [sortDescriptor])
        return (try? context.fetch(descriptor)) ?? []
    }

    
    func update(fromDto dto: ActivityDTO) {
        self.name = dto.name
        self.slug = dto.slug
        self.parentRid = dto.parent_id
        self.icon = dto.icon
        self.selectable = dto.selectable
        self.archived = dto.archived
        self.syncStatus = .synced
        
        self.allowedCapabilities = dto.allowed_capabilities?.compactMap { ActivityCapability(rawValue: $0) } ?? []
        self.requiredCapabilities = dto.required_capabilities?.compactMap { ActivityCapability(rawValue: $0) } ?? []
        self.disallowedCapabilities = dto.disallowed_capabilities?.compactMap { ActivityCapability(rawValue: $0) } ?? []
        self.allowedPlaceRids = dto.allowed_place_ids ?? []
        self.allowedPlaceTypeRids = dto.allowed_place_type_ids ?? []
    }
    
    func allowsPlace(_ place: Place) -> Bool {
        if allowedPlaceRids.isEmpty && allowedPlaceTypeRids.isEmpty {
            return true
        }
        if let pRid = place.rid, allowedPlaceRids.contains(pRid) {
            return true
        }
        if !place.allPlaceTypeRids.isDisjoint(with: allowedPlaceTypeRids) {
            return true
        }
        return false
    }
        
    func isValid() -> Bool {
        guard slug.isNotUnset() && name.isNotUnset() else { return false }
        
        if let pRid = parentRid, let currentRid = rid {
            guard pRid != currentRid else {
                return false
            }
        }
        
        return true
    }
    
    func canLogDetails() -> Bool {
        return allowedCapabilities.count >= 1
    }
    
    var hasUnsyncedChanges: Bool {
        if self.syncStatus != .synced {
            return true
        }
        return self.children.contains(where: { $0.hasUnsyncedChanges }) || self.optionMappings.contains(where: { $0.hasUnsyncedChanges })
    }
    
    var optionalChildren: [Activity]? { children.isEmpty ? nil : children.sorted(by: { $0.name < $1.name}) }
    
    var cachedOptionalChildren: [Activity]? {
        let cached = children.filter { $0.cache == true }
        return cached.isEmpty ? nil : cached.sorted(by: { $0.name < $1.name })
    }

    
}

// MARK: - Data Transfer Objects (DTOs)

struct ActivityDTO: Codable, Identifiable {
    let id: Int
    let name: String
    let slug: String
    let parent_id: Int?
    let icon: String?
    let allowed_capabilities: [String]?
    let required_capabilities: [String]?
    let disallowed_capabilities: [String]?
    let allowed_place_ids: [Int]?
    let allowed_place_type_ids: [Int]?
    let selectable: Bool
    let archived: Bool
    
}

struct ActivityPayload: Codable, InitializableWithModel {
    let name: String
    let slug: String
    let parent_id: Int?
    let icon: String?
    let allowed_capabilities: [String]
    let required_capabilities: [String]
    let disallowed_capabilities: [String]
    let allowed_place_ids: [Int]?
    let allowed_place_type_ids: [Int]?
    let selectable: Bool
    let archived: Bool
    
    typealias Model = Activity
    
    init?(from activity: Activity) {
        guard activity.isValid() else { return nil }
        
        self.name = activity.name
        self.slug = activity.slug
        self.parent_id = activity.parentRid
        self.icon = activity.icon
        self.allowed_capabilities = activity.allowedCapabilities.map { $0.rawValue }
        self.required_capabilities = activity.requiredCapabilities.map { $0.rawValue }
        self.disallowed_capabilities = activity.disallowedCapabilities.map { $0.rawValue }
        self.allowed_place_ids = activity.allowedPlaceRids.isEmpty ? nil : activity.allowedPlaceRids
        self.allowed_place_type_ids = activity.allowedPlaceTypeRids.isEmpty ? nil : activity.allowedPlaceTypeRids
        self.selectable = activity.selectable
        self.archived = activity.archived
    }
}


struct ActivityEditor: CachableModel, EditorProtocol, Capable {
    var name: String
    var slug: String
    var parentRid: Int?
    var parent: Activity? {
        didSet {
            parentRid = parent?.rid
        }
    }
    var icon: String?
    var allowedCapabilities: [ActivityCapability] = []
    var requiredCapabilities: [ActivityCapability] = []
    var disallowedCapabilities: [ActivityCapability] = []
    var allowedPlaceRids: [Int] = []
    var allowedPlaceTypeRids: [Int] = []
    var selectable: Bool = true
    var cache: Bool = true
    var archived: Bool = false
    
    typealias Model = Activity
    
    init(from activity: Activity) {
        self.name = activity.name
        self.slug = activity.slug
        self.parent = activity.parent
        self.parentRid = activity.parentRid
        self.icon = activity.icon
        self.allowedCapabilities = activity.allowedCapabilities
        self.requiredCapabilities = activity.requiredCapabilities
        self.disallowedCapabilities = activity.disallowedCapabilities
        self.allowedPlaceRids = activity.allowedPlaceRids
        self.allowedPlaceTypeRids = activity.allowedPlaceTypeRids
        self.selectable = activity.selectable
        self.cache = activity.cache
        self.archived = activity.archived
    }
    
    func apply(to activity: Activity) {
        activity.name = self.name
        activity.slug = self.slug
        activity.parent = self.parent
        activity.parentRid = self.parentRid
        activity.icon = self.icon
        activity.allowedCapabilities = self.allowedCapabilities
        activity.requiredCapabilities = self.requiredCapabilities
        activity.disallowedCapabilities = self.disallowedCapabilities
        activity.allowedPlaceRids = self.allowedPlaceRids
        activity.allowedPlaceTypeRids = self.allowedPlaceTypeRids
        activity.selectable = self.selectable
        activity.cache = self.cache
        activity.archived = self.archived
    }
}


extension Activity: Equatable {
    static func == (lhs: Activity, rhs: Activity) -> Bool {
        lhs.id == rhs.id
    }
}
