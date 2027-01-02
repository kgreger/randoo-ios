import CoreGraphics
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

    /// How far the list over the map is pulled up.
    enum ListHeight {
        case low, third, half

        static let lowPoints: CGFloat = 110
        static let thirdShare: CGFloat = 0.3
        static let halfShare: CGFloat = 0.5

        /// Height it covers, measured from the bottom edge of the screen.
        func points(mapHeight: CGFloat, safeBottom: CGFloat) -> CGFloat {
            switch self {
            case .low: Self.lowPoints + safeBottom
            case .third: mapHeight * Self.thirdShare
            case .half: mapHeight * Self.halfShare
            }
        }
    }

    /// Height of the plan capsule and the space around it.
    static let titlePoints: CGFloat = 64

    /// The space at the top and the bottom that covers the map, so the rider
    /// stays in the middle of what is left.
    static func followInsets(list: ListHeight, mapHeight: CGFloat,
                             safeTop: CGFloat, safeBottom: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
        (safeTop + titlePoints, list.points(mapHeight: mapHeight, safeBottom: safeBottom))
    }
}
