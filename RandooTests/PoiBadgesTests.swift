import XCTest
@testable import Randoo

/// Same rules as poiBadges.ts in the web app.
final class PoiBadgesTests: XCTestCase {
    private func poi(_ attributes: [String: String]) -> Poi {
        Poi(id: "p", osm_id: 1, osm_type: "node", lat: 48, lon: 9, category_id: "x", name: nil,
            opening_hours: nil, hours_week: nil, attributes: attributes, distance_to_route_m: 0,
            distance_along_route_m: 0, meeting_point: LatLon(lat: 48, lon: 9), connector_path: [], is_routed: false)
    }

    func test_shopOnlyForFuelStations() {
        XCTAssertEqual(PoiBadges.keys(for: poi(["shop": "convenience"]), categoryId: "fuel_station"), ["badges.shop"])
        XCTAssertEqual(PoiBadges.keys(for: poi(["shop": "no"]), categoryId: "fuel_station"), [])
        XCTAssertEqual(PoiBadges.keys(for: poi(["shop": "bakery"]), categoryId: "bakery"), [])
    }

    func test_feeSeasonalAndUncheckedSpring() {
        XCTAssertEqual(PoiBadges.keys(for: poi(["fee": "yes", "seasonal": "summer"]), categoryId: "toilet"),
                       ["badges.fee", "badges.seasonal"])
        XCTAssertEqual(PoiBadges.keys(for: poi([:]), categoryId: "spring"), ["badges.unchecked"])
        XCTAssertEqual(PoiBadges.keys(for: poi(["drinking_water": "yes"]), categoryId: "spring"), [])
    }
}
