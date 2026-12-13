//
//  OneTimePlaceSheet.swift
//  HDMV
//

import SwiftUI
import HDMVCore
import SwiftData

/// Lightweight sheet triggered by long-pressing the "Place" header to record
/// an ad-hoc / one-time place directly in `log_details.place` without polluting `data_places`.
struct OneTimePlaceSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    @Binding var placeDetails: PlaceDetails?
    
    @Query(FetchDescriptor<City>(
        predicate: #Predicate { $0.cache == true && $0.archived == false },
        sortBy: [SortDescriptor(\.name)]
    ))
    private var cities: [City]
    
    @Query(FetchDescriptor<PlaceType>(
        predicate: #Predicate { $0.archived == false },
        sortBy: [SortDescriptor(\.name)]
    ))
    private var placeTypes: [PlaceType]
    
    @State private var customName: String = ""
    @State private var selectedCityRid: Int?
    @State private var selectedPlaceTypeRid: Int?
    @State private var coordsText: String = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Section("One-Time Place") {
                    TextField("Place name (e.g. Boulangerie, Belvédère)", text: $customName)
                        .autocorrectionDisabled(false)
                    
                    Picker("City (optional)", selection: $selectedCityRid) {
                        Text("None").tag(nil as Int?)
                        ForEach(cities) { city in
                            Text(city.name).tag(city.rid as Int?)
                        }
                    }
                    
                    Picker("Place Type (optional)", selection: $selectedPlaceTypeRid) {
                        Text("None").tag(nil as Int?)
                        ForEach(placeTypes) { pt in
                            Text(pt.name).tag(pt.rid as Int?)
                        }
                    }
                    
                    TextField("Coordinates: lat, lon (optional)", text: $coordsText)
                        .keyboardType(.numbersAndPunctuation)
                        .font(.footnote.monospaced())
                }
                
                if placeDetails?.isOneTimePlace == true {
                    Section {
                        Button("Clear One-Time Place", role: .destructive) {
                            placeDetails = nil
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("One-Time Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                        dismiss()
                    }
                    .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                customName = placeDetails?.customName ?? ""
                selectedCityRid = placeDetails?.cityId
                selectedPlaceTypeRid = placeDetails?.placeTypeId
                if let coords = placeDetails?.coordinates, coords.count >= 2 {
                    coordsText = "\(coords[1]), \(coords[0])"
                }
            }
        }
    }
    
    private func parseCoordinates(_ input: String) -> [Double]? {
        let parts = input
            .split(separator: ",")
            .compactMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        guard parts.count == 2 else { return nil }
        // Stored as GeoJSON [lon, lat] while entered as familiar "lat, lon"
        return [parts[1], parts[0]]
    }
    
    private func save() {
        let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        placeDetails = PlaceDetails(
            placeId: nil,
            customName: trimmed,
            cityId: selectedCityRid,
            placeTypeId: selectedPlaceTypeRid,
            coordinates: parseCoordinates(coordsText),
            place: nil
        )
    }
}
