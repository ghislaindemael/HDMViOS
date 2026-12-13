//
//  PlaceDisplayView.swift
//  HDMV
//
//  Created by Ghislain Demael on 23.09.2025.
//


import SwiftUI
import HDMVCore
import SwiftData

struct PlaceDisplayView: View {
    
    @Environment(\.modelContext) private var modelContext
    @Query private var places: [Place]
    
    private let placeRid: Int?
    private let showMapPin: Bool
    private let color: Color
    private let fontWeight: Font.Weight
    
    private var place: Place? {
        places.first
    }

    init(
        placeRid: Int?,
        showMapPin: Bool = false,
        color: Color? = .red,
        fontWeight: Font.Weight? = .regular
    ) {
        self.placeRid = placeRid
        self.showMapPin = showMapPin
        self.color = color ?? .red
        self.fontWeight = fontWeight ?? .regular
        
        if let rid = placeRid {
            _places = Query(filter: #Predicate { $0.rid == rid })
        } else {
            _places = Query(filter: #Predicate { _ in false })
        }
    }
    
    var body: some View {
        HStack(spacing: 6) {
            if let place = place {
                if let icon = place.resolvedPlaceType?.icon, !icon.isEmpty {
                    IconView(iconString: icon, size: showMapPin ? 22 : 16)
                } else if showMapPin {
                    IconView(iconString: "mappin.circle")
                }
                let cityName = place.resolvedCity?.name ?? "—"
                
                Text("\(cityName) – \(place.name)")

            } else if let id = placeRid, id > 0 {
                if showMapPin {
                    IconView(iconString: "mappin.circle", tint: .orange)
                }
                Text("Place uncached")
                    .foregroundStyle(.orange)
            } else {
                if showMapPin { IconView(iconString: "mappin.circle", tint: color) }
                Text("Place unset")
                    .foregroundStyle(color)
                    .fontWeight(fontWeight)
            }
        }
    }
}
