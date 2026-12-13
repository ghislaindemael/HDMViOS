//
//  VehicleSelectorView.swift
//  HDMV
//
//  Created by Ghislain Demael on 24.09.2025.
//


import SwiftUI
import HDMVCore
import SwiftData

struct VehicleSelectorView: View {
    @Environment(\.modelContext) private var modelContext
    
    @Binding var selectedVehicle: Vehicle?
    @Binding var amDriver: Bool
    
    @Query(FetchDescriptor<Vehicle>(
        predicate: #Predicate { $0.cache == true && $0.name != nil },
            sortBy: [SortDescriptor(\.name)]))
    private var vehicles: [Vehicle]
    
    @State private var isShowingVehiclesSheet: Bool = false
    
    private var isDrivableSelected: Bool {
        guard let vehicle = selectedVehicle else { return false }
        return vehicle.isDrivable
    }
    
    private var selectedVehicleLabel: String {
        guard let selected = selectedVehicle else {
            return "None"
        }
        let name = selected.name ?? "Unnamed"
        if !vehicles.contains(where: { $0.id == selected.id }) {
            return selected.cache ? name : "\(name) (Uncached)"
        }
        return name
    }
    
    var body: some View {
        VStack(alignment: .leading) {
            LabeledContent("Vehicle") {
                Menu {
                    Picker("Vehicle", selection: $selectedVehicle) {
                        Text("None").tag(nil as Vehicle?)
                        if let selected = selectedVehicle, !vehicles.contains(where: { $0.id == selected.id }) {
                            Text(selected.cache ? (selected.name ?? "Unnamed") : "\(selected.name ?? "Unnamed") (Uncached)")
                                .tag(selected as Vehicle?)
                        }
                        ForEach(vehicles) { vehicle in
                            Text(vehicle.name!).tag(vehicle as Vehicle?)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    
                    Divider()
                    Button {
                        isShowingVehiclesSheet = true
                    } label: {
                        Label("Show all vehicles", systemImage: "list.bullet")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(selectedVehicleLabel)
                            .lineLimit(1)
                            .id(selectedVehicleLabel)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .foregroundStyle(.primary)
                    .transaction { $0.animation = nil }
                }
            }
            if isDrivableSelected {
                Toggle("Am I the driver", isOn: $amDriver)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .sheet(isPresented: $isShowingVehiclesSheet) {
            VehiclesPage(isSheet: true)
        }
        .onChange(of: isDrivableSelected) { _, isDrivable in
            if !isDrivable {
                amDriver = false
            }
        }
    }
}
