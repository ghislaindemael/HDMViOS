//
//  UTType+Extensions.swift
//  HDMV
//
//  Created by Ghislain Demael on 08.10.2025.
//


import UniformTypeIdentifiers

extension UTType {
    static var gpx: UTType {
        UTType(importedAs: "com.topografix.gpx")
    }
    
    static var fit: UTType {
        UTType(filenameExtension: "fit") ?? .data
    }
}
