//
//  FITParserService.swift
//  HDMV
//
//  Created by Ghislain Demael on 12.12.2026.
//

import Foundation
import HDMVCore
import CoreLocation

/// Zero-dependency binary Garmin/Strava/Wahoo `.fit` parser returning `ParsedGPXData`
/// so `.fit` files plug directly into `GPXImportSheet` and `PathDetailSheet`.
final class FITParserService {
    
    static let shared = FITParserService()
    
    private static let semicircleToDegrees: Double = 180.0 / pow(2.0, 31.0)
    /// Seconds between Unix epoch (1970-01-01) and FIT epoch (1989-12-31T00:00:00Z).
    private static let fitEpochOffset: TimeInterval = 631_065_600.0
    
    private static let invalidSInt32: Int32 = Int32.max        // 0x7FFFFFFF
    private static let invalidUInt32: UInt32 = UInt32.max      // 0xFFFFFFFF
    private static let invalidUInt16: UInt16 = UInt16.max      // 0xFFFF
    
    private struct FieldDef {
        let num: UInt8
        let size: Int
        let baseType: UInt8
    }
    
    private struct MessageDef {
        let globalMsgNum: UInt16
        let littleEndian: Bool
        let fields: [FieldDef]
        let devFieldsByteSize: Int
    }
    
    /// Parses a `.fit` file at `url` and returns metrics, GeoJSON coordinates, and timestamps.
    /// Returns `nil` if the file is not a valid FIT file or contains no GPS track points.
    func parse(url: URL) -> ParsedGPXData? {
        guard let data = try? Data(contentsOf: url) else {
            print("❌ FITParserService: Could not read file at \(url.path)")
            return nil
        }
        return parse(data: data)
    }
    
    func parse(data: Data) -> ParsedGPXData? {
        let bytes = [UInt8](data)
        let totalLen = bytes.count
        guard totalLen >= 14 else { return nil }
        
        var geojsonCoords: [[Double]] = []
        var locations: [CLLocation] = []
        var elevations: [Double?] = []
        
        var firstTimestamp: Date?
        var lastTimestamp: Date?
        
        // Session message (globalMsgNum == 18) summary fallbacks
        var sessionDistance: Double?
        var sessionAscent: Double?
        var sessionDescent: Double?
        var sessionStartTime: Date?
        
        var fileOffset = 0
        
        while fileOffset + 12 <= totalLen {
            let headerSize = Int(bytes[fileOffset])
            guard headerSize >= 12, fileOffset + headerSize <= totalLen else { break }
            
            // Verify ".FIT" ASCII signature at bytes 8..11
            guard bytes[fileOffset + 8] == 0x2E, // '.'
                  bytes[fileOffset + 9] == 0x46, // 'F'
                  bytes[fileOffset + 10] == 0x49, // 'I'
                  bytes[fileOffset + 11] == 0x54  // 'T'
            else {
                break
            }
            
            let dataSize = Int(readUInt32(bytes, offset: fileOffset + 4, littleEndian: true))
            let dataEnd = min(fileOffset + headerSize + dataSize, totalLen)
            
            var offset = fileOffset + headerSize
            var localDefs: [UInt8: MessageDef] = [:]
            
            while offset < dataEnd {
                let recordHeader = bytes[offset]
                offset += 1
                
                let isCompressedTs = (recordHeader & 0x80) != 0
                
                if !isCompressedTs && (recordHeader & 0x40) != 0 {
                    // Definition message
                    let hasDevFields = (recordHeader & 0x20) != 0
                    let localMsgType = recordHeader & 0x0F
                    
                    guard offset + 5 <= dataEnd else { break }
                    offset += 1 // reserved
                    let littleEndian = bytes[offset] == 0
                    offset += 1
                    let globalMsgNum = readUInt16(bytes, offset: offset, littleEndian: littleEndian)
                    offset += 2
                    let numFields = Int(bytes[offset])
                    offset += 1
                    
                    var fields: [FieldDef] = []
                    fields.reserveCapacity(numFields)
                    for _ in 0..<numFields {
                        guard offset + 3 <= dataEnd else { break }
                        let num = bytes[offset]
                        let size = Int(bytes[offset + 1])
                        let baseType = bytes[offset + 2]
                        offset += 3
                        fields.append(FieldDef(num: num, size: size, baseType: baseType))
                    }
                    
                    var devFieldsByteSize = 0
                    if hasDevFields && offset < dataEnd {
                        let numDevFields = Int(bytes[offset])
                        offset += 1
                        for _ in 0..<numDevFields {
                            guard offset + 3 <= dataEnd else { break }
                            devFieldsByteSize += Int(bytes[offset + 1])
                            offset += 3
                        }
                    }
                    
                    localDefs[localMsgType] = MessageDef(
                        globalMsgNum: globalMsgNum,
                        littleEndian: littleEndian,
                        fields: fields,
                        devFieldsByteSize: devFieldsByteSize
                    )
                } else {
                    // Data message (normal or compressed timestamp)
                    let localMsgType: UInt8 = isCompressedTs
                        ? (recordHeader >> 5) & 0x03
                        : recordHeader & 0x0F
                    
                    guard let def = localDefs[localMsgType] else { break }
                    
                    var rawLat: Int32?
                    var rawLon: Int32?
                    var rawAlt: UInt16?
                    var rawEnhancedAlt: UInt32?
                    var rawTimestamp: UInt32?
                    
                    var rawSessStart: UInt32?
                    var rawSessDist: UInt32?
                    var rawSessAscent: UInt16?
                    var rawSessDescent: UInt16?
                    
                    let isRecord = def.globalMsgNum == 20
                    let isSession = def.globalMsgNum == 18
                    
                    for field in def.fields {
                        guard offset + field.size <= dataEnd else {
                            offset = dataEnd
                            break
                        }
                        
                        if isRecord {
                            switch field.num {
                            case 0 where field.size == 4:
                                let v = readInt32(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidSInt32 { rawLat = v }
                            case 1 where field.size == 4:
                                let v = readInt32(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidSInt32 { rawLon = v }
                            case 2 where field.size == 2:
                                let v = readUInt16(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidUInt16 { rawAlt = v }
                            case 78 where field.size == 4:
                                let v = readUInt32(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidUInt32 { rawEnhancedAlt = v }
                            case 253 where field.size == 4:
                                let v = readUInt32(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidUInt32 { rawTimestamp = v }
                            default:
                                break
                            }
                        } else if isSession {
                            switch field.num {
                            case 2 where field.size == 4:
                                let v = readUInt32(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidUInt32 { rawSessStart = v }
                            case 9 where field.size == 4:
                                let v = readUInt32(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidUInt32 { rawSessDist = v }
                            case 22 where field.size == 2:
                                let v = readUInt16(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidUInt16 { rawSessAscent = v }
                            case 23 where field.size == 2:
                                let v = readUInt16(bytes, offset: offset, littleEndian: def.littleEndian)
                                if v != Self.invalidUInt16 { rawSessDescent = v }
                            default:
                                break
                            }
                        }
                        
                        offset += field.size
                    }
                    
                    offset += def.devFieldsByteSize
                    
                    if isRecord {
                        let pointDate = rawTimestamp.map {
                            Date(timeIntervalSince1970: Double($0) + Self.fitEpochOffset)
                        }
                        if let d = pointDate {
                            if firstTimestamp == nil { firstTimestamp = d }
                            lastTimestamp = d
                        }
                        
                        if let rLat = rawLat, let rLon = rawLon {
                            let lat = Double(rLat) * Self.semicircleToDegrees
                            let lon = Double(rLon) * Self.semicircleToDegrees
                            if lat >= -90, lat <= 90, lon >= -180, lon <= 180 {
                                let ele: Double?
                                if let enh = rawEnhancedAlt {
                                    ele = Double(enh) / 5.0 - 500.0
                                } else if let alt = rawAlt {
                                    ele = Double(alt) / 5.0 - 500.0
                                } else {
                                    ele = nil
                                }
                                
                                let ts = pointDate?.timeIntervalSince1970 ?? 0.0
                                geojsonCoords.append([lon, lat, ele ?? 0.0, ts])
                                locations.append(CLLocation(latitude: lat, longitude: lon))
                                elevations.append(ele)
                            }
                        }
                    } else if isSession {
                        if let s = rawSessStart {
                            sessionStartTime = Date(timeIntervalSince1970: Double(s) + Self.fitEpochOffset)
                        }
                        if let d = rawSessDist { sessionDistance = Double(d) / 100.0 }
                        if let a = rawSessAscent { sessionAscent = Double(a) }
                        if let desc = rawSessDescent { sessionDescent = Double(desc) }
                    }
                }
            }
            
            // Advance past data + 2-byte CRC (supports chained FIT files)
            fileOffset = fileOffset + headerSize + dataSize + 2
        }
        
        guard !geojsonCoords.isEmpty else {
            print("⚠️ FITParserService: No GPS points found in FIT file.")
            return nil
        }
        
        var totalDistance: Double = 0.0
        var totalGain: Double = 0.0
        var totalLoss: Double = 0.0
        
        if locations.count > 1 {
            for i in 1..<locations.count {
                totalDistance += locations[i].distance(from: locations[i - 1])
                if let prevEle = elevations[i - 1], let curEle = elevations[i] {
                    let diff = curEle - prevEle
                    if diff > 0 {
                        totalGain += diff
                    } else {
                        totalLoss += abs(diff)
                    }
                }
            }
        }
        
        let finalDistance = totalDistance > 0 ? totalDistance : (sessionDistance ?? 0.0)
        let finalGain = sessionAscent ?? totalGain
        let finalLoss = sessionDescent ?? totalLoss
        
        let timeStart = firstTimestamp ?? sessionStartTime ?? .now
        let timeEnd = lastTimestamp ?? timeStart
        
        print("✅ FITParserService: Parsed \(geojsonCoords.count) GPS points (\(String(format: "%.2f", finalDistance / 1000)) km).")
        
        return ParsedGPXData(
            metrics: PathMetrics(
                distance: finalDistance,
                elevationGain: finalGain,
                elevationLoss: finalLoss
            ),
            geojsonCoordinates: GeoJSONLineString(coordinates: geojsonCoords),
            timeStart: timeStart,
            timeEnd: timeEnd
        )
    }
    
    // MARK: - Binary Helpers
    
    private func readUInt16(_ bytes: [UInt8], offset: Int, littleEndian: Bool) -> UInt16 {
        if littleEndian {
            return UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
        }
        return (UInt16(bytes[offset]) << 8) | UInt16(bytes[offset + 1])
    }
    
    private func readUInt32(_ bytes: [UInt8], offset: Int, littleEndian: Bool) -> UInt32 {
        if littleEndian {
            return UInt32(bytes[offset])
                | (UInt32(bytes[offset + 1]) << 8)
                | (UInt32(bytes[offset + 2]) << 16)
                | (UInt32(bytes[offset + 3]) << 24)
        }
        return (UInt32(bytes[offset]) << 24)
            | (UInt32(bytes[offset + 1]) << 16)
            | (UInt32(bytes[offset + 2]) << 8)
            | UInt32(bytes[offset + 3])
    }
    
    private func readInt32(_ bytes: [UInt8], offset: Int, littleEndian: Bool) -> Int32 {
        return Int32(bitPattern: readUInt32(bytes, offset: offset, littleEndian: littleEndian))
    }
}
