//
//  VehicleSelectorView.swift
//  HDMV
//
//  Created by Ghislain Demael on 24.09.2025.
//


import SwiftUI
import HDMVCore
import SwiftData

struct CitySelectorView: View {
    @Binding var selectedCity: City?
    var title: String = "City"
    
    @Query(FetchDescriptor<City>(
        predicate: #Predicate { $0.cache == true },
        sortBy: [SortDescriptor(\.slug)]))
    private var cachedCities: [City]
    
    @State private var isShowingCitiesSheet: Bool = false
    
    private var selectedCityLabel: String {
        guard let selected = selectedCity else {
            return "None"
        }
        if !cachedCities.contains(where: { $0.id == selected.id }) {
            return selected.cache ? selected.name : "\(selected.name) (Uncached)"
        }
        return selected.name
    }
    
    var body: some View {
        LabeledContent(title) {
            Menu {
                Picker(title, selection: $selectedCity) {
                    Text("None").tag(nil as City?)
                    if let selected = selectedCity, !cachedCities.contains(where: { $0.id == selected.id }) {
                        Text(selected.cache ? selected.name : "\(selected.name) (Uncached)")
                            .tag(selected as City?)
                    }
                    ForEach(cachedCities) { city in
                        Text(city.name).tag(city as City?)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                
                Divider()
                Button {
                    isShowingCitiesSheet = true
                } label: {
                    Label("Show all cities", systemImage: "list.bullet")
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectedCityLabel)
                        .lineLimit(1)
                        .id(selectedCityLabel)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .foregroundStyle(.primary)
                .transaction { $0.animation = nil }
            }
        }
        .sheet(isPresented: $isShowingCitiesSheet) {
            CitiesPage(isSheet: true)
        }
    }
}
