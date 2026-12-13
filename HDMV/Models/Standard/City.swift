//
//  City.swift
//  HDMV
//
//  Created by Ghislain Demael on 17.06.2025.
//

import Foundation
import SwiftData

@Model
final class City: CatalogueModel{
    
    @Attribute(.unique) var rid: Int?
    var slug: String
    var name: String
    var countryRid: Int?
    var parentRid: Int?

    var cache: Bool = false
    var archived: Bool = false
    var syncStatusRaw: String = SyncStatus.unsynced.rawValue
    
    typealias Payload = CityPayload
    typealias DTO = CityDTO
    typealias Editor = CityEditor
    
    // MARK: Relationships
    
    @Relationship(deleteRule: .nullify)
    var country: Country?
    
    // MARK: Relationship conformance
    
    @Relationship(deleteRule: .nullify, inverse: \Place.city)
    var places: [Place]?
    
    @Relationship(deleteRule: .nullify, inverse: \City.children)
    var parentCity: City?
    
    var children: [City]?
    
    // MARK: - Init
    init(
        rid: Int? = nil,
        slug: String = "!unset",
        name: String = "Unset",
        countryRid: Int? = nil,
        parentRid: Int? = nil,
        cache: Bool = false,
        archived: Bool = false,
        syncStatus: SyncStatus = .unsynced
    ) {
        self.slug = slug
        self.name = name
        self.rid = rid
        self.countryRid = countryRid
        self.parentRid = parentRid
        self.cache = cache
        self.archived = archived
        self.syncStatusRaw = syncStatus.rawValue
    }
    
    // MARK: - Convenience from DTO
    convenience init(fromDto dto: CityDTO) {
        self.init(cache: false)
        self.rid = dto.id
        self.slug = dto.slug
        self.name = dto.name
        self.countryRid = dto.country_id
        self.parentRid = dto.parent_id
        self.archived = dto.archived
        self.syncStatusRaw = SyncStatus.synced.rawValue
    }
    
    func update(fromDto dto: CityDTO) {
        self.slug = dto.slug
        self.name = dto.name
        self.countryRid = dto.country_id
        self.parentRid = dto.parent_id
        self.archived = dto.archived
        self.syncStatusRaw = SyncStatus.synced.rawValue
    }
    
    func isValid() -> Bool {
        guard slug.isNotUnset(), name.isNotUnset() else { return false }
        return countryRid != nil
    }
    
    var sortedChildren: [City] {
        children?.sorted { $0.slug < $1.slug } ?? []
    }
    
    var resolvedCountry: Country? {
        if let country = self.country {
            return country
        }
        if let cRid = self.countryRid, let context = self.modelContext {
            let predicate = #Predicate<Country> { $0.rid == cRid }
            var descriptor = FetchDescriptor(predicate: predicate)
            descriptor.fetchLimit = 1
            if let fetched = try? context.fetch(descriptor).first {
                return fetched
            }
        }
        if let parent = self.parentCity {
            return parent.resolvedCountry
        }
        return nil
    }
    
    var resolvedTimeZone: TimeZone? {
        resolvedCountry?.resolvedTimeZone
    }
}

struct CityDTO: Codable, Identifiable, Sendable {
    var id: Int
    var slug: String
    var name: String
    var country_id: Int
    var parent_id: Int?
    var archived: Bool
}

struct CityPayload: Codable, InitializableWithModel {
    typealias Model = City
    var slug: String
    var name: String
    var country_id: Int
    var parent_id: Int?
    var archived: Bool
    
    init?(from city: City) {
        guard city.isValid(),
              let countryRid = city.countryRid else {
            return nil
        }
        
        self.slug = city.slug
        self.name = city.name
        self.country_id = countryRid
        self.parent_id = city.parentRid
        self.archived = city.archived
    }
}

struct CityEditor: CachableModel, EditorProtocol {
    var slug: String?
    var name: String?
    var countryRid: Int?
    var country: Country?
    var parentRid: Int?
    var parentCity: City?
    var cache: Bool
    var archived: Bool
    
    init(from city: City) {
        self.slug = city.slug
        self.name = city.name
        self.countryRid = city.countryRid
        self.country = city.country
        self.parentRid = city.parentRid
        self.parentCity = city.parentCity
        self.cache = city.cache
        self.archived = city.archived
    }
    
    func apply(to city: City) {
        if let slug = self.slug { city.slug = slug }
        if let name = self.name { city.name = name }
        
        city.setCountry(country, fallbackRid: countryRid)
        city.setParentCity(parentCity, fallbackRid: parentRid)

        city.cache = self.cache
        city.archived = self.archived
    }
}

extension City: LinkedParentCity {}
