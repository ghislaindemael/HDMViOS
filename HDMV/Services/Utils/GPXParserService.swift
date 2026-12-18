//
//  ParsedGPXData.swift
//  HDMV
//
//  Created by Ghislain Demael on 08.10.2025.
//

import Foundation
import HDMVCore
import CoreLocation
import CoreGPX

class GPXParserService {
    
    static let shared = GPXParserService()
    
    /// Parses a GPX file and returns distance/elevation metrics, GeoJSON coordinates, and timestamps.
    func parse(url: URL) -> ParsedGPXData? {
        guard let data = try? Data(contentsOf: url) else {
            print("❌ GPXParserService: Could not read file at \(url.path(percentEncoded: false))")
            return nil
        }
        return parse(data: data)
    }

    func parse(data: Data) -> ParsedGPXData? {
        guard let gpx = GPXParser(withData: data).parsedData() else {
            print("❌ CoreGPX failed to parse GPX data.")
            return nil
        }
        
        print("✅ Successfully parsed GPX file.")
        
        var totalDistance: Double = 0.0
        var totalGain: Double = 0.0
        var totalLoss: Double = 0.0
        var geojsonCoords: [[Double]] = []
        
        let allPoints = gpx.tracks.flatMap { $0.segments }.flatMap { $0.points }
        let timeStart = gpx.metadata?.time ?? allPoints.first?.time ?? .now
        let timeEnd = allPoints.last?.time ?? timeStart
        
        for track in gpx.tracks {
            for segment in track.segments {
                let metrics = calculateMetrics(for: segment.points)
                totalDistance += metrics.distance
                totalGain += metrics.gain
                totalLoss += metrics.loss
                
                geojsonCoords.append(contentsOf: convertPointsToGeoJSON(segment.points))
            }
        }
        
        let metrics = PathMetrics(
            distance: totalDistance,
            elevationGain: totalGain,
            elevationLoss: totalLoss
        )
        
        let geojsonTrack = GeoJSONLineString(coordinates: geojsonCoords)
        
        return ParsedGPXData(
            metrics: metrics,
            geojsonCoordinates: geojsonTrack,
            timeStart: timeStart,
            timeEnd: timeEnd
        )
    }
    
    // MARK: - Helpers
    
    private func calculateMetrics(for points: [GPXTrackPoint]) -> (distance: Double, gain: Double, loss: Double) {
        guard points.count > 1 else { return (0, 0, 0) }
        
        var distance: Double = 0.0
        var gain: Double = 0.0
        var loss: Double = 0.0
        
        for i in 1..<points.count {
            let previousPoint = points[i-1]
            let currentPoint = points[i]
            
            if let prevLat = previousPoint.latitude,
               let prevLon = previousPoint.longitude,
               let curLat = currentPoint.latitude,
               let curLon = currentPoint.longitude {
                
                let prevLocation = CLLocation(latitude: prevLat, longitude: prevLon)
                let curLocation = CLLocation(latitude: curLat, longitude: curLon)
                distance += curLocation.distance(from: prevLocation)
            }
            
            if let prevEle = previousPoint.elevation, let curEle = currentPoint.elevation {
                let diff = curEle - prevEle
                if diff > 0 {
                    gain += diff
                } else {
                    loss += abs(diff)
                }
            }
        }
        
        return (distance, gain, loss)
    }
    
    private func convertPointsToGeoJSON(_ points: [GPXTrackPoint]) -> [[Double]] {
        var coords: [[Double]] = []
        for point in points {
            if let lat = point.latitude, let lon = point.longitude {
                let alt = point.elevation ?? 0.0
                let timestamp = point.time?.timeIntervalSince1970 ?? 0.0
                
                coords.append([lon, lat, alt, timestamp])
            }
        }
        return coords
    }
}
