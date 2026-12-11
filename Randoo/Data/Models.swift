import CoreLocation
import Foundation

/// Latitude and longitude in degrees. The web app and the stored plan use
/// [lat, lon] pairs; MapLibre and GeoJSON want [lon, lat], so convert only at
/// the map.
struct LatLon: Codable, Hashable {
    var lat: Double
    var lon: Double

    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }

    /// Reads a stored [lat, lon] pair.
    init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
    }

    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        lat = try container.decode(Double.self)
        lon = try container.decode(Double.self)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(lat)
        try container.encode(lon)
    }
}

struct PlanSummary: Codable, Identifiable, Hashable {
    struct Route: Codable, Hashable {
        let id: String
        let name: String
        let distance_m: Double?
    }

    let id: String
    let name: String
    let category_ids: [String]
    let radius_m: Int
    let poi_count: Int
    let updated_at: String
    let routes: Route?
}

struct Plan: Codable, Identifiable {
    struct Route: Codable {
        let id: String
        let name: String
        let gpx: String
    }

    let id: String
    let name: String
    let category_ids: [String]
    let radius_m: Int
    let pois: [Poi]
    let excluded_poi_ids: [String]?
    let hide_excluded: Bool?
    let type_overrides: [String: String]?
    let routes: Route?

    /// The points to show as hits: everything the rider did not deselect.
    var visiblePois: [Poi] {
        let excluded = Set(excluded_poi_ids ?? [])
        return pois.filter { !excluded.contains($0.id) }
    }

    /// The category to show for a point: a type the rider set by hand wins.
    func categoryId(for poi: Poi) -> String {
        type_overrides?[poi.id] ?? poi.category_id
    }
}

struct Poi: Codable, Identifiable, Hashable {
    let id: String
    let osm_id: Int64?
    let osm_type: String?
    let lat: Double
    let lon: Double
    let category_id: String
    let name: String?
    let opening_hours: String?
    let hours_week: HoursWeek?
    let attributes: [String: String]?
    let distance_to_route_m: Double
    let distance_along_route_m: Double
    let meeting_point: LatLon
    let connector_path: [LatLon]
    let is_routed: Bool

    var position: LatLon { LatLon(lat: lat, lon: lon) }

    /// The path from the route to the point. A routed connector ends at the
    /// nearest spot on the path network, often a few metres short of the
    /// point itself; that last bit is added so the line reaches the point.
    var pathToPoi: [LatLon] {
        guard connector_path.count >= 2 else { return [meeting_point, position] }
        guard let last = connector_path.last, Geo.haversineM(last, position) > 2 else { return connector_path }
        return connector_path + [position]
    }

    static func == (a: Poi, b: Poi) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// One stretch of a day in minutes since midnight (1440 = end of day).
/// `u`: state unknown rather than open, `oe`: open end ("11:00+").
struct HoursSegment: Codable, Hashable {
    let s: Int
    let e: Int
    let c: String?
    let u: Int?
    let oe: Int?

    var isUnknown: Bool { u == 1 }
    var isOpenEnd: Bool { oe == 1 }
}

/// The parsed week from the data build. `days` runs Monday to Sunday,
/// `ph` is null when the value says nothing about public holidays.
struct HoursWeek: Codable, Hashable {
    let v: Int?
    let ws: String?
    let days: [[HoursSegment]]
    let ph: [HoursSegment]?
    let seasonal: Bool?

    var isUsable: Bool { days.count == 7 }
}
