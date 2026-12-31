import XCTest
@testable import Randoo

/// Expected values come from positionOnRoute and routeLengthM in the web
/// app (frontend/src/lib/geo.ts), run on the same inputs.
final class RouteGeometryTests: XCTestCase {
    private func check(_ segments: [[LatLon]], length: Double, cases: [(LatLon, Double, Double)],
                       file: StaticString = #filePath, line: UInt = #line) {
        let route = RouteGeometry(segments: segments)
        XCTAssertEqual(route.lengthM, length, accuracy: 1e-6, file: file, line: line)
        for (point, along, off) in cases {
            let p = route.position(of: point)!
            XCTAssertEqual(p.alongM, along, accuracy: 1e-6, "along at \(point)", file: file, line: line)
            XCTAssertEqual(p.offM, off, accuracy: 1e-6, "off at \(point)", file: file, line: line)
        }
    }

    func test_straight() {
        check([[LatLon(lat: 48, lon: 9), LatLon(lat: 48, lon: 9.01), LatLon(lat: 48.01, lon: 9.01)]],
              length: 1855.9885528208356,
              cases: [
            (LatLon(lat: 48.0005, lon: 9.005), 372.0196431878006, 55.59746332254484),
            (LatLon(lat: 48.005, lon: 9.0102), 1300.0139195985475, 14.879343447017414),
            (LatLon(lat: 47.99, lon: 8.99), 0, 1337.9985991444628),
            (LatLon(lat: 48.02, lon: 9.02), 1855.9885528208356, 1337.7579810295538),
        ])
    }

    func test_twoSegments() {
        check([[LatLon(lat: 48, lon: 9), LatLon(lat: 48, lon: 9.01)], [LatLon(lat: 48.05, lon: 9.05), LatLon(lat: 48.06, lon: 9.05), LatLon(lat: 48.06, lon: 9.06)]],
              length: 2599.1620908526997,
              cases: [
            (LatLon(lat: 48.001, lon: 9.002), 148.80785727514672, 111.1949266442996),
            (LatLon(lat: 48.055, lon: 9.0501), 1300.0139195985475, 7.432457153874503),
            (LatLon(lat: 48.06, lon: 9.055), 2227.5753218370965, 0),
            (LatLon(lat: 48.03, lon: 9.03), 744.0392863754693, 2675.355542569079),
        ])
    }

    func test_loop() {
        check([[LatLon(lat: 48, lon: 9), LatLon(lat: 48, lon: 9.02), LatLon(lat: 48.01, lon: 9.02), LatLon(lat: 48.01, lon: 9), LatLon(lat: 48, lon: 9), LatLon(lat: 47.99, lon: 9)]],
              length: 6311.71646907007,
              cases: [
            (LatLon(lat: 48.0001, lon: 9.001), 74.40392848104575, 11.119492664825003),
            (LatLon(lat: 48.005, lon: 9), 4643.792569401625, 0),
            (LatLon(lat: 48.0102, lon: 9.01), 3343.922886123206, 22.23898532885992),
        ])
    }

    func test_duplicateVertex() {
        check([[LatLon(lat: 50.1, lon: 7.1), LatLon(lat: 50.1, lon: 7.1), LatLon(lat: 50.11, lon: 7.12)]],
              length: 1808.580249837978,
              cases: [
            (LatLon(lat: 50.105, lon: 7.11), 904.2901249187712, 3.310671002903658e-10),
        ])
    }

    /// On a loop that passes the same place twice, the window keeps the
    /// position on the pass the rider is on.
    func test_windowStaysOnCurrentPass() {
        // About 15 km out and 15 km back, longer than the window.
        let out = (0...20).map { LatLon(lat: 48.0, lon: 9.0 + Double($0) * 0.01) }
        let back = (0...20).map { LatLon(lat: 48.0001, lon: 9.2 - Double($0) * 0.01) }
        let route = RouteGeometry(segments: [out + back])
        let point = LatLon(lat: 48.00006, lon: 9.05)
        let whole = route.position(of: point)!
        XCTAssertGreaterThan(whole.alongM, route.lengthM / 2, "nearest is the way back")
        let tracked = route.track(point, lastAlongM: 3_000)!
        XCTAssertLessThan(tracked.alongM, route.lengthM / 2, "window keeps the way out")
        XCTAssertEqual(route.track(point, lastAlongM: nil), whole)
    }

    /// A first fix far away must not pin the position to that route-km.
    func test_findsTheRiderOutsideTheWindow() {
        // About 45 km straight east.
        let line = (0...60).map { LatLon(lat: 48.0, lon: 9.0 + Double($0) * 0.01) }
        let route = RouteGeometry(segments: [line])
        let home = route.track(LatLon(lat: 48.2, lon: 9.5), lastAlongM: nil)!
        XCTAssertGreaterThan(home.alongM, 30_000)

        let start = route.track(LatLon(lat: 48.0001, lon: 9.001), lastAlongM: home.alongM)!
        XCTAssertLessThan(start.alongM, 200)

        // Off the route near its start: not clear enough to leave the window.
        let beside = route.track(LatLon(lat: 48.001, lon: 9.001), lastAlongM: home.alongM)!
        XCTAssertGreaterThan(beside.alongM, 30_000)
    }

    func test_pointAtAlong() {
        let route = RouteGeometry(segments: [[LatLon(lat: 48, lon: 9), LatLon(lat: 48, lon: 9.01)]])
        let mid = route.point(atAlongM: route.lengthM / 2)!
        XCTAssertEqual(mid.lon, 9.005, accuracy: 1e-9)
    }
}
