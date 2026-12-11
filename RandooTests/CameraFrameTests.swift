import XCTest
@testable import Randoo

final class CameraFrameTests: XCTestCase {
    private let meeting = LatLon(lat: 52.2373, lon: 4.8348)
    private var poi: Poi {
        Poi(id: "p", osm_id: 1, osm_type: "node", lat: 52.2375, lon: 4.8346, category_id: "fuel_station",
            name: nil, opening_hours: nil, hours_week: nil, attributes: nil, distance_to_route_m: 25,
            distance_along_route_m: 1000, meeting_point: meeting, connector_path: [meeting, LatLon(lat: 52.2375, lon: 4.8346)],
            is_routed: false)
    }

    func test_farAwayRiderIsLeftOut() {
        let duesseldorf = LatLon(lat: 51.2277, lon: 6.7735)
        XCTAssertFalse(CameraFrame.points(for: poi, user: duesseldorf).contains(duesseldorf))
    }

    func test_nearbyRiderIsFramed() {
        let near = LatLon(lat: 52.24, lon: 4.84)
        XCTAssertTrue(CameraFrame.points(for: poi, user: near).contains(near))
    }

    func test_shortPathGetsMinimumSpan() {
        let box = CameraFrame.bounds(CameraFrame.points(for: poi, user: nil), minSpanM: 250)!
        let width = Geo.haversineM(LatLon(lat: box.sw.lat, lon: box.sw.lon), LatLon(lat: box.sw.lat, lon: box.ne.lon))
        let height = Geo.haversineM(box.sw, LatLon(lat: box.ne.lat, lon: box.sw.lon))
        XCTAssertEqual(width, 250, accuracy: 1)
        XCTAssertEqual(height, 250, accuracy: 1)
    }

    func test_longPathKeepsItsOwnSize() {
        let points = [LatLon(lat: 52.0, lon: 4.8), LatLon(lat: 52.01, lon: 4.82)]
        let box = CameraFrame.bounds(points, minSpanM: 250)!
        XCTAssertEqual(box.sw.lat, points[0].lat, accuracy: 1e-9)
        XCTAssertEqual(box.sw.lon, points[0].lon, accuracy: 1e-9)
        XCTAssertEqual(box.ne.lat, points[1].lat, accuracy: 1e-9)
        XCTAssertEqual(box.ne.lon, points[1].lon, accuracy: 1e-9)
    }
}
