//
//  QuoteRowView.swift
//  HDMV
//
//  Created by Ghislain Demael on 05.06.2026.
//

import SwiftUI
import HDMVCore
import SwiftData

struct QuoteRowView: View {
    @Environment(\.modelContext) private var modelContext
    let quote: Quote
    var selectedDate: Date? = nil
    var showParentBadge: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                IconView(
                    iconString: "quote.bubble",
                    size: 24,
                    tint: .primary
                )
                DateDisplayView(
                    date: quote.timeStart,
                    selectedDate: selectedDate ?? quote.timeStart,
                    timeZone: quote.resolvedStartTimeZone(in: modelContext)
                )
                .font(.subheadline)
                .foregroundColor(.secondary)
                Spacer()
                SyncStatusIndicator(status: quote.syncStatus)
            }
            
            Text(quote.text.isEmpty ? "No text" : quote.text)
                .font(.body)
                .italic()
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.secondaryBackground)
                )
            
            if !quote.persons.isEmpty || (quote.authorString?.isEmpty == false) {
                HStack(spacing: 4) {
                    if !quote.persons.isEmpty {
                        Text("🗣️ \(quote.persons.formattedNames())")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                    if let author = quote.authorString, !author.isEmpty {
                        Text(quote.persons.isEmpty ? "— \(author)" : "(+ \(author))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            if let details = quote.details, !details.isEmpty {
                Text(details)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            if showParentBadge {
                ParentBadgeRowView(
                    parentInstance: quote.parentInstance,
                    parentTrip: quote.parentTrip,
                    parentInteraction: quote.parentInteraction
                )
            }
            
            LifeContextsDisplayView(contextRids: quote.contextRids)
            
            if let mediaList = quote.decodedLogDetails?.media, !mediaList.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(mediaList.indices, id: \.self) { index in
                        let details = mediaList[index]
                        DataMediaItemPillView(itemId: details.itemId, mediaDetails: details)
                    }
                }
            }
        }
        .padding()
        .background(Color.primaryBackground)
        .cornerRadius(12)
    }
}
