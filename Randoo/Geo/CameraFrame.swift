import Foundation

/// What the map shows when a point is picked.
enum CameraFrame {
    /// The rider's own location is only framed with the point when it is at
    /// most this far away; from further off it would shrink the point to a
    /// dot at the edge.
    static let userNearPoiM = 2_000.0
    /// The smallest stretch the map shows around a point, so a path of a few
    /// metres does not zoom in to single houses.
    static let poiMinSpanM = 250.0

    static func points(for poi: Poi, user: LatLon?) -> [LatLon] {
        var points = poi.pathToPoi + [poi.meeting_point]
        if let user, Geo.haversineM(user, poi.position) <= userNearPoiM { points.append(user) }
        return points
    }

    /// South-west and north-east corners around the points, widened about
    /// the centre to at least `minSpanM` in both directions.
    static func bounds(_ points: [LatLon], minSpanM: Double) -> (sw: LatLon, ne: LatLon)? {
        guard let first = points.first else { return nil }
        var sw = first, ne = first
        for p in points {
            sw.lat = min(sw.lat, p.lat); sw.lon = min(sw.lon, p.lon)
            ne.lat = max(ne.lat, p.lat); ne.lon = max(ne.lon, p.lon)
        }
        let centre = LatLon(lat: (sw.lat + ne.lat) / 2, lon: (sw.lon + ne.lon) / 2)
        let metresPerDegLat = Double.pi / 180 * Geo.earthRadiusM
        let metresPerDegLon = metresPerDegLat * cos(centre.lat * .pi / 180)
        let halfLat = max((ne.lat - sw.lat) / 2, minSpanM / 2 / metresPerDegLat)
        let halfLon = max((ne.lon - sw.lon) / 2, minSpanM / 2 / metresPerDegLon)
        return (LatLon(lat: centre.lat - halfLat, lon: centre.lon - halfLon),
                LatLon(lat: centre.lat + halfLat, lon: centre.lon + halfLon))
    }
}
