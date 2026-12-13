//
//  ActivityRowView.swift
//  HDMV
//
//  Created by Ghislain Demael on 14.03.2026.
//

import SwiftUI
import HDMVCore

struct TransactionTypeRowView: View {
    
    let type: TransactionType
    let onCacheToggle: (TransactionType) -> Void
    
    var body: some View {
        HStack {
            IconView(iconString: type.icon ?? "")
            Text(type.name)
            Spacer()
            CatalogueRowControlsView(model: type, onToggle: onCacheToggle)
        }
        .foregroundStyle(.primary)
    }
}
