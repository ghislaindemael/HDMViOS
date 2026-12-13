//
//  Vehicle+LabelView.swift
//  HDMV
//

import SwiftUI
import HDMVCore

extension Vehicle {
    @ViewBuilder
    var labelView: some View {
        HStack(spacing: 6) {
            if type != .unset {
                IconView(iconString: type.icon, size: 16)
            }
            Text(self.label)
        }
    }
}

extension VehicleType {
    @ViewBuilder
    var labelView: some View {
        HStack(spacing: 6) {
            IconView(iconString: self.icon, size: 16)
            Text(self.name)
        }
    }
}
