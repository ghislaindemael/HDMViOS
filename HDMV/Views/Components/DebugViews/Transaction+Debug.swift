import SwiftUI
import HDMVCore

extension Transaction: DebugViewable {
    var debugView: some View {
        VStack(alignment: .leading, spacing: 6) {
            // MARK: - Identity & Sync
            HStack {
                if let rid = rid {
                    Text("Remote ID: \(rid)")
                } else {
                    Text("Unsynced")
                        .bold()
                        .foregroundStyle(.orange)
                }
                Spacer()
                SyncStatusIndicator(status: syncStatus)
            }
            
            // MARK: - Dates
            Text("Start: \(timeStart.formatted(date: .abbreviated, time: .shortened))")
            
            if let timeEnd {
                Text("End: \(timeEnd.formatted(date: .abbreviated, time: .shortened))")
            } else {
                Text("End: In Progress")
            }
            
            if let executionDate {
                Text("Exec: \(executionDate.formatted(date: .abbreviated, time: .shortened))")
            }
            
            Divider()
            
            // MARK: - Financials
            if let amount, let currency {
                Text("Amount: \(amount.formatted()) \(currency)")
            } else {
                Text("Amount/Currency: Unset")
                    .bold()
                    .foregroundStyle(.red)
            }
            
            if let realAmount {
                Text("Real Amount: \(realAmount.formatted())")
            }
            
            if let myCost {
                Text("My Cost: \(myCost.formatted())")
            }
            
            if let bankAmount, let bankCurrency {
                Text("Bank Amount: \(bankAmount.formatted()) \(bankCurrency)")
            }
            
            if let sourceAccountRid {
                Text("Source Account RID: \(sourceAccountRid) (\(sourceAccount != nil ? "✅ Loaded" : "❌ Missing"))")
            } else {
                Text("Source Account RID: Unset")
                    .foregroundStyle(.secondary)
            }
            
            if let targetAccountRid {
                Text("Target Account RID: \(targetAccountRid) (\(targetAccount != nil ? "✅ Loaded" : "❌ Missing"))")
            } else {
                Text("Target Account RID: Unset")
                    .foregroundStyle(.secondary)
            }
            
            Divider()
            
            // MARK: - Relationships
            if let typeRid {
                Text("Type RID: \(typeRid) (\(type != nil ? "✅ Loaded" : "❌ Missing"))")
            } else {
                Text("Type RID: Unset")
                    .bold()
                    .foregroundStyle(.red)
            }
            
            if let parentInstanceRid {
                Text("Parent Instance RID: \(parentInstanceRid) (\(parentInstance != nil ? "✅ Loaded" : "❌ Missing"))")
            } else {
                Text("Parent Instance RID: Unset")
                    .foregroundStyle(.secondary)
            }
            
            if !contextRids.isEmpty {
                Text("Context RIDs: \(contextRids.map(String.init).joined(separator: ", "))")
            } else {
                Text("Context RIDs: None")
                    .foregroundStyle(.secondary)
            }
            
            Divider()
            
            // MARK: - Details
            Text("Details: \(details ?? "N/A")")
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(10)
    }
}
