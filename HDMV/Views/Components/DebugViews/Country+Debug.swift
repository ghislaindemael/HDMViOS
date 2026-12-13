import SwiftUI
import HDMVCore

extension Country: DebugViewable {
    var debugView: some View {
        VStack(alignment: .leading) {
            if let rid = rid {
                Text("Remote ID: \(rid)")
            } else {
                Text("Unsynced")
                    .bold()
                    .foregroundStyle(.orange)
            }
            NamedStringDisplayView(name: "Name", value: name)
            NamedStringDisplayView(name: "Slug", value: slug)
            NamedStringDisplayView(name: "TimeZone", value: effectiveTimeZoneIdentifier)
            NamedStringDisplayView(name: "SyncStatus", value: syncStatusRaw)
        }
    }
}
