//
//  TripActivityAttributes.swift
//  HDMV
//

import ActivityKit
import Foundation

struct TripActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var title: String
        var iconEmoji: String?
        var sfSymbol: String
        var timeStart: Date
        var timeEnd: Date? = nil
        var isStopped: Bool = false
    }

    var tripIdentifier: String
}
