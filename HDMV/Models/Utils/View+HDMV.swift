//
//  View+HDMV.swift
//  HDMV
//
//  Created by Ghislain Demael on 25.09.2025.
//

import SwiftUI
import HDMVCore

extension View {
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}
