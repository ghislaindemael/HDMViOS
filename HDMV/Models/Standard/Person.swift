//
//  Person.swift
//  HDMV
//
//  Created by Ghislain Demael on 28.06.2025.
//

import Foundation
import SwiftData

@Model
final class Person: CatalogueModel, EditableModel, CachableObject {
    @Attribute(.unique) var rid: Int?
    @Attribute(.unique) var slug: String
    var name: String
    var familyName: String
    var surname: String?
    var birthdate: Date?
    var cache: Bool = false
    var archived: Bool = false
    @Attribute var syncStatusRaw: String = SyncStatus.undef.rawValue

    typealias Payload = PersonPayload
    typealias DTO = PersonDTO
    typealias Editor = PersonEditor
    
    // MARK: Relationship conformance
    
    @Relationship(deleteRule: .nullify, inverse: \Interaction.persons)
    var interactions: [Interaction]?
    
    @Relationship(deleteRule: .nullify, inverse: \ActivityInstance.persons)
    var activityInstances: [ActivityInstance]?
    
    @Relationship(deleteRule: .nullify, inverse: \Trip.persons)
    var trips: [Trip]?
    
    // MARK: Init
    
    init(
        rid: Int? = nil,
        slug: String = "unset",
        name: String = "Unset",
        familyName: String = "unset",
        surname: String? = nil,
        birthdate: Date? = nil,
        cache: Bool = false,
        archived: Bool = false,
        syncStatus: SyncStatus = .unsynced
    ) {
        self.rid = rid;
        self.slug = slug;
        self.name = name;
        self.familyName = familyName;
        self.surname = surname;
        self.birthdate = birthdate;
        self.cache = cache;
        self.archived = archived
        self.syncStatus = .unsynced
    }
    
    convenience init(fromDto dto: DTO){
        self.init(cache: false)
        self.rid = dto.id
        self.slug = dto.slug
        self.name = dto.name
        self.familyName = dto.family_name
        self.surname = dto.surname
        if let birthdateString = dto.birthdate {
            self.birthdate = DateFormatter.dateOnly.date(from: birthdateString)
        }
        self.archived = dto.archived
        self.syncStatus = .synced
    }
    
    func update(fromDto dto: DTO) {
        self.slug = dto.slug
        self.name = dto.name
        self.familyName = dto.family_name
        self.surname = dto.surname
        if let birthdateString = dto.birthdate {
            self.birthdate = DateFormatter.dateOnly.date(from: birthdateString)
        }
        self.archived = dto.archived
        self.syncStatus = .synced
    }
    
    func isValid() -> Bool {
        return slug.isNotUnset() && name.isNotUnset() && familyName.isNotUnset();
    }
    
    var fullName: String {
        var str = "\(familyName) \(name)"
        if let surname = surname, !surname.isEmpty {
            str += " (\(surname))"
        }
        return str
    }
    
}

// MARK: - DTOs for Network
struct PersonDTO: Codable, Identifiable, Sendable {
    var id: Int
    var slug: String
    var name: String
    var family_name: String
    var surname: String?
    var birthdate: String?
    var archived: Bool
}

struct PersonPayload: Codable, Sendable, InitializableWithModel {
    var slug: String
    var name: String
    var family_name: String
    var surname: String?
    var birthdate: String?
    var archived: Bool
    
    typealias Model = Person
    
    init?(from person: Person) {
        guard person.isValid() else { return nil }
        
        self.slug = person.slug
        self.name = person.name
        self.family_name = person.familyName
        self.surname = person.surname
        if let birthdate = person.birthdate {
            self.birthdate = DateFormatter.dateOnly.string(from: birthdate)
        }
        self.archived = person.archived
    }

}

struct PersonEditor: CachableModel, EditorProtocol {
    var slug: String
    var name: String
    var familyName: String
    var surname: String?
    var birthdate: Date?
    var cache: Bool
    var archived: Bool
    
    typealias Model = Person
    
    init(from person: Person) {
        self.slug = person.slug
        self.name = person.name
        self.familyName = person.familyName
        self.surname = person.surname
        self.birthdate = person.birthdate
        self.cache = person.cache
        self.archived = person.archived
    }
    
    func apply(to person: Person) {
        person.slug = self.slug
        person.name = self.name
        person.familyName = self.familyName
        person.surname = self.surname
        person.birthdate = self.birthdate
        person.cache = self.cache
        person.archived = self.archived
    }
}
