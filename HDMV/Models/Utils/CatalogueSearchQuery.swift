//
//  CatalogueSearchQuery.swift
//  HDMV
//

import SwiftUI

/// Parses a catalogue search string supporting `:c` / `:cached` / `!c` / `!cached`
/// and `:u` / `:uncached` / `!u` / `!uncached` filter tokens alongside free-text search terms
/// (e.g. `:c`, `!u`, `:c geneva`, `viano !u`).
struct CatalogueSearchQuery {
    let raw: String
    let cacheFilter: Bool?
    let text: String
    
    var isActive: Bool {
        cacheFilter != nil || !text.isEmpty
    }
    
    init(_ rawQuery: String) {
        self.raw = rawQuery
        let tokens = rawQuery.split(whereSeparator: \.isWhitespace)
        var parsedCache: Bool? = nil
        var remainingTokens: [Substring] = []
        
        for token in tokens {
            switch token.lowercased() {
            case ":c", ":cached", "!c", "!cached":
                parsedCache = true
            case ":u", ":uncached", "!u", "!uncached":
                parsedCache = false
            default:
                remainingTokens.append(token)
            }
        }
        
        self.cacheFilter = parsedCache
        self.text = remainingTokens.joined(separator: " ")
    }
    
    /// Checks whether a cachable item matches both the optional cache filter and the remaining text predicate.
    func matches(cache: Bool, textMatch: (String) -> Bool) -> Bool {
        if let requiredCache = cacheFilter, cache != requiredCache {
            return false
        }
        if !text.isEmpty && !textMatch(text) {
            return false
        }
        return true
    }
}

extension View {
    func catalogueSearchable(text: Binding<String>, prompt: String) -> some View {
        self.searchable(text: text, prompt: prompt)
    }
}
