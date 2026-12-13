import SwiftUI
import HDMVCore
import SwiftData

struct ComposedFoodEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var item: ComposedFood
    
    var body: some View {
        NavigationStack {
            ComposedFoodEditorForm(item: $item)
                .navigationTitle("Edit Food")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            FoodClipboardManager.copy(food: item)
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                    }
                }
        }
    }
}

struct ComposedFoodEditorForm: View {
    @Binding var item: ComposedFood
    
    @Query private var foodItems: [DataFoodItem]
    
    @State private var showingItemSelector = false
    
    private var availableUnits: [String] {
        var units: [String] = []
        let base = foodItems.first?.effectiveBaseUnit?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        if base == "g" {
            units.append("g")
        } else if base == "ml" {
            units.append("ml")
        } else if let base = base, !base.isEmpty {
            units.append(base)
        } else {
            units.append(contentsOf: ["g", "ml"])
        }
        
        if let firstItem = foodItems.first {
            for size in firstItem.effectiveServingSizes {
                if !units.contains(size.unitName) {
                    units.append(size.unitName)
                }
            }
        }
        
        if let current = item.unit, !units.contains(current) {
            let isConflicting = (base == "g" && current.lowercased() == "ml") || (base == "ml" && current.lowercased() == "g")
            if !isConflicting {
                units.append(current)
            }
        }
        return units
    }
    
    init(item: Binding<ComposedFood>) {
        self._item = item
        
        if let rid = item.wrappedValue.foodItemRid {
            let predicate = #Predicate<DataFoodItem> { $0.rid == rid }
            _foodItems = Query(filter: predicate)
        } else {
            let predicate = #Predicate<DataFoodItem> { _ in false }
            _foodItems = Query(filter: predicate)
        }
    }
    
    var body: some View {
        Form {
            Section("Identity") {
                if item.foodItemRid == nil {
                    TextField("Food Name", text: Binding(
                        get: { item.rawText ?? "" },
                        set: { item.rawText = $0.isEmpty ? nil : $0 }
                    ))
                    .font(.headline)
                } else {
                    Text(item.rawText ?? "Unknown Item")
                        .font(.headline)
                }
                
                TextField("Details / Notes", text: Binding(
                    get: { item.details ?? "" },
                    set: { item.details = $0.isEmpty ? nil : $0 }
                ), axis: .vertical)
                .lineLimit(2...4)
                
                Picker("Course", selection: Binding(
                    get: { item.course ?? .entree },
                    set: { item.course = $0 }
                )) {
                    ForEach(CourseType.allCases) { course in
                        Text(course.rawValue).tag(course)
                    }
                }
            }
            
            Section("Quantity") {
                HStack {
                    TextField("Amount", value: Binding(
                        get: { item.quantity ?? 0 },
                        set: { item.quantity = $0 == 0 ? nil : $0 }
                    ), format: .number)
                    .keyboardType(.decimalPad)
                    
                    Spacer()
                    
                    Picker("", selection: Binding(
                        get: { item.unit ?? "g" },
                        set: { item.unit = $0 }
                    )) {
                        ForEach(availableUnits, id: \.self) { unit in
                            Text(unit).tag(unit as String?)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
            }
            
            Section("Custom Macros") {
                NavigationLink(destination: FoodMacrosEditView(
                    macros: $item.snapshottedMacros,
                    subtitle: "Custom Macros"
                )) {
                    FoodMacrosSummaryView(macros: item.snapshottedMacros)
                }
            }
            
            if let foodItem = foodItems.first, let mappings = foodItem.optionMappings, !mappings.isEmpty {
                let sortedMappings = mappings.sorted(by: { $0.priority < $1.priority })
                Section("Options") {
                    ForEach(sortedMappings) { mapping in
                        if let option = mapping.foodOption {
                            let optionBinding = Binding<String>(
                                get: { item.options?[option.slug] ?? "" },
                                set: { newValue in
                                    if item.options == nil { item.options = [:] }
                                    if newValue.isEmpty {
                                        item.options?[option.slug] = nil
                                    } else {
                                        item.options?[option.slug] = newValue
                                    }
                                }
                            )
                            
                            switch option.typeRaw {
                            case "boolean":
                                Toggle(option.name, isOn: Binding(
                                    get: { optionBinding.wrappedValue == "true" },
                                    set: { optionBinding.wrappedValue = $0 ? "true" : "false" }
                                ))
                            case "dropdown":
                                Picker(option.name, selection: optionBinding) {
                                    Text("None").tag("")
                                    if let values = option.enumValues {
                                        ForEach(values, id: \.self) { val in
                                            Text(val).tag(val)
                                        }
                                    }
                                }
                            default:
                                TextField(option.name, text: optionBinding)
                            }
                        }
                    }
                }
            }
            
            if let children = item.children, !children.isEmpty {
                Section("Ingredients") {
                    ForEach(children.indices, id: \.self) { idx in
                        NavigationLink(destination: ComposedFoodEditorForm(item: Binding(
                            get: { item.children![idx] },
                            set: { item.children![idx] = $0 }
                        ))
                        .navigationTitle(item.children![idx].rawText ?? "Ingredient")
                        ) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(children[idx].rawText ?? "Unknown Food")
                                        .foregroundColor(.primary)
                                    if let details = children[idx].details, !details.isEmpty {
                                        Text(details)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                    }
                                    if let qty = children[idx].quantity {
                                        Text(String(format: "%.1f", qty) + " " + (children[idx].unit ?? ""))
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                            }
                        }
                    }
                    .onDelete { indices in
                        item.children?.remove(atOffsets: indices)
                        if item.children?.isEmpty == true {
                            item.children = nil
                        }
                    }
                }
            }
            
            Section {
                Button("Add Ingredient") {
                    showingItemSelector = true
                }
            }
        }
        .sheet(isPresented: $showingItemSelector) {
            FoodItemSelectorSheet(course: nil) { newFood in
                if item.children == nil {
                    item.children = []
                }
                item.children?.append(newFood)
            }
        }
    }
}
