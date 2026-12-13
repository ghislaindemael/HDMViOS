//
//  ActivityMetadata.swift
//  HDMV
//
//  Created by Ghislain Demael on 01.08.2025.
//

// MARK: The JSON objects

struct MediaDetails: Codable, Sendable {
    var itemId: Int
    var progress: String? // e.g. "Chapter 4", "Pages 40-90", "S1E4"
    
    // Structured Tracking Fields
    var season: Int?
    var episode: Int?
    var tome: Int?
    
    // Completion Metrics
    var percentage: Int? // 0 to 100
    var time: Int? // Typically minutes
}

struct PlaceDetails: Codable, @unchecked Sendable {
    var placeId: Int?
    var customName: String?
    var cityId: Int?
    var placeTypeId: Int?
    var coordinates: [Double]? // [lon, lat]
    var place: Place?
    
    var isOneTimePlace: Bool {
        placeId == nil && !(customName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }
    
    enum CodingKeys: String, CodingKey {
        case placeId
        case customName
        case cityId
        case placeTypeId
        case coordinates
        // place is intentionally skipped
    }
    
    mutating func removeFields() {
        self.place = nil
    }
}

// MARK: The handler

struct LogDetails: Codable, @unchecked Sendable {
    var food: FoodDetails?
    
    // Modern Activity media logs
    var media: [MediaDetails]?
    
    var place: PlaceDetails?
    
    // Phase B: Generic Options Engine
    var options: [String: String]?
    
    mutating func removeFields() {
        place?.removeFields()
    }
    
    mutating func cleanEmptyOptions() {
        if let opts = options {
            let filtered = opts.filter { !$0.value.isEmpty }
            options = filtered.isEmpty ? nil : filtered
        }
    }
}
