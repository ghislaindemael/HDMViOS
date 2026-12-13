//
//  PlaceTypeRowView.swift
//  HDMV
//

import SwiftUI
import HDMVCore

struct PlaceTypeRowView: View {
    
    let placeType: PlaceType
    var onCacheToggle: ((PlaceType) -> Void)? = nil
    
    var body: some View {
        HStack(spacing: 10) {
            if let icon = placeType.icon, !icon.isEmpty {
                IconView(iconString: icon, size: 18)
            }
            VStack(alignment: .leading, spacing: 2) {
                UnsettableTextView(
                    text: placeType.name,
                    font: .body,
                    isItalicized: placeType.archived
                )
                if placeType.slug.isNotUnset() {
                    Text(placeType.slug)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if placeType.allowsSecondaryTypes {
                Image(systemName: "square.stack")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            CatalogueRowControlsView(model: placeType, onToggle: onCacheToggle)
        }
        .foregroundStyle(.primary)
    }
}
