import XCTest
@testable import Randoo

/// Same rules as poiBadges.ts in the web app.
final class PoiBadgesTests: XCTestCase {
    private func poi(_ attributes: [String: String], hours: String? = nil, week: HoursWeek? = nil) -> Poi {
        Poi(id: "p", osm_id: 1, osm_type: "node", lat: 48, lon: 9, category_id: "x", name: nil,
            opening_hours: hours, hours_week: week, attributes: attributes, distance_to_route_m: 0,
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

    private func week(_ day: [HoursSegment], ph: [HoursSegment]? = nil, seasonal: Bool? = nil) -> HoursWeek {
        HoursWeek(v: 1, ws: "2026-12-14", days: Array(repeating: day, count: 7), ph: ph, seasonal: seasonal)
    }

    private func seg(_ s: Int, _ e: Int, c: String? = nil, u: Int? = nil, oe: Int? = nil) -> HoursSegment {
        HoursSegment(s: s, e: e, c: c, u: u, oe: oe)
    }

    func test_alwaysOpenFromTheParsedWeek() {
        XCTAssertEqual(PoiBadges.keys(for: poi(["shop": "yes"], week: week([seg(0, 1440)])), categoryId: "fuel_station"),
                       ["badges.always_open", "badges.shop"])
        XCTAssertTrue(OpeningHours.isAlwaysOpen(poi([:], week: week([seg(720, 1440), seg(0, 720)]))))
        XCTAssertFalse(OpeningHours.isAlwaysOpen(poi([:], week: week([seg(60, 1440)]))))
        XCTAssertFalse(OpeningHours.isAlwaysOpen(poi([:], week: week([seg(0, 1440)], ph: []))))
        XCTAssertFalse(OpeningHours.isAlwaysOpen(poi([:], week: week([seg(0, 1440)], seasonal: true))))
        XCTAssertFalse(OpeningHours.isAlwaysOpen(poi([:], week: week([seg(0, 1440, c: "by appointment")]))))
        XCTAssertFalse(OpeningHours.isAlwaysOpen(poi([:], week: week([seg(0, 1440, u: 1)]))))
        XCTAssertFalse(OpeningHours.isAlwaysOpen(poi([:], week: week([seg(0, 1440, oe: 1)]))))
    }

    func test_alwaysOpenFromTheValueAsMapped() {
        XCTAssertTrue(OpeningHours.isAlwaysOpen(poi([:], hours: "24/7")))
        XCTAssertTrue(OpeningHours.isAlwaysOpen(poi([:], hours: "Mo-Su 00:00-24:00")))
        XCTAssertFalse(OpeningHours.isAlwaysOpen(poi([:], hours: "Mo-Fr 08:00-18:00")))
        XCTAssertFalse(OpeningHours.isAlwaysOpen(poi([:])))
    }
}
