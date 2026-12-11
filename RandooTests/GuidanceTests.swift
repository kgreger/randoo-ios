import XCTest
@testable import Randoo

final class GuidanceTests: XCTestCase {
    /// A route running east along 48°N, with a point 0.002° north of
    /// km ~0.75, reached by a two-leg path.
    private let route = RouteGeometry(segments: [(0...30).map { LatLon(lat: 48, lon: 9 + Double($0) * 0.001) }])

    private func poi(routed: Bool = true) -> Poi {
        let meeting = LatLon(lat: 48, lon: 9.01)
        return Poi(id: "p1", osm_id: 1, osm_type: "node", lat: 48.002, lon: 9.011, category_id: "bakery",
                   name: "Bäckerei", opening_hours: nil, hours_week: nil, attributes: nil,
                   distance_to_route_m: 230, distance_along_route_m: route.position(of: meeting)!.alongM,
                   meeting_point: meeting,
                   connector_path: [meeting, LatLon(lat: 48.002, lon: 9.01), LatLon(lat: 48.002, lon: 9.011)],
                   is_routed: routed)
    }

    func test_toPoiFromMeetingPointIsWholePath() {
        let p = poi()
        let state = GuideMath.toPoi(p, user: p.meeting_point)
        XCTAssertEqual(state.remainingM, Geo.lengthM(p.connector_path), accuracy: 0.5)
        XCTAssertEqual(state.bearing!, 0, accuracy: 1, "heads north first")
        XCTAssertFalse(state.arrived)
        XCTAssertFalse(state.dashed)
    }

    func test_toPoiHalfwayAndArrival() {
        let p = poi()
        let corner = LatLon(lat: 48.002, lon: 9.01)
        let state = GuideMath.toPoi(p, user: corner)
        XCTAssertEqual(state.remainingM, Geo.haversineM(corner, p.position), accuracy: 0.5)
        XCTAssertEqual(state.bearing!, 90, accuracy: 1, "then east")
        XCTAssertTrue(GuideMath.toPoi(p, user: LatLon(lat: 48.002, lon: 9.0109)).arrived)
    }

    func test_beforeTurnoffFollowsRouteFirst() {
        let p = poi()
        let user = LatLon(lat: 48, lon: 9.005)
        let state = GuideMath.toPoi(p, user: user, route: route)
        let toMeeting = Geo.haversineM(user, p.meeting_point)
        XCTAssertEqual(state.remainingM, toMeeting + Geo.lengthM(p.connector_path), accuracy: 1)
        XCTAssertEqual(state.bearing!, 90, accuracy: 1, "east along the route, not straight at the point")
        XCTAssertEqual(state.line.first, user)
        XCTAssertTrue(state.line.contains(p.meeting_point))
        XCTAssertEqual(state.line.last, p.position)
        // At the turn-off the point's own path takes over.
        XCTAssertEqual(GuideMath.toPoi(p, user: p.meeting_point, route: route).bearing!, 0, accuracy: 1)
    }

    func test_straightConnectorIsDashed() {
        XCTAssertTrue(GuideMath.toPoi(poi(routed: false), user: nil).dashed)
    }

    func test_strictReturnGoesBackToMeetingPoint() {
        let p = poi()
        let state = GuideMath.back(p, mode: .strict, user: p.position, route: route)
        XCTAssertEqual(state.target, p.meeting_point)
        XCTAssertEqual(state.remainingM, Geo.lengthM(p.connector_path), accuracy: 0.5)
        XCTAssertTrue(GuideMath.back(p, mode: .strict, user: LatLon(lat: 48.0001, lon: 9.01), route: route).arrived)
    }

    func test_flexibleReturnHeadsForNearestPointAhead() {
        let p = poi()
        // At the point, the route is nearest further east (9.011), ahead of
        // the meeting point.
        let state = GuideMath.back(p, mode: .flexible, user: p.position, route: route)
        XCTAssertEqual(state.target.lon, 9.011, accuracy: 1e-6)
        XCTAssertTrue(state.dashed)
        XCTAssertEqual(state.remainingM, Geo.haversineM(p.position, state.target), accuracy: 0.01)
    }

    func test_flexibleReturnNeverGoesBehindMeetingPoint() {
        let p = poi()
        let behind = LatLon(lat: 48.002, lon: 9.005)
        let target = GuideMath.flexibleTarget(p, user: behind, route: route)!
        XCTAssertEqual(target.lon, p.meeting_point.lon, accuracy: 1e-6)
        // Falls back to the strict path when the target is the meeting point.
        let state = GuideMath.back(p, mode: .flexible, user: behind, route: route)
        XCTAssertEqual(state.target, p.meeting_point)
    }

    func test_routedPathShortOfPointIsExtendedToIt() {
        let meeting = LatLon(lat: 48, lon: 9.01)
        let short = LatLon(lat: 48.0019, lon: 9.01)
        let p = Poi(id: "p2", osm_id: 2, osm_type: "way", lat: 48.002, lon: 9.0101, category_id: "kiosk",
                    name: nil, opening_hours: nil, hours_week: nil, attributes: nil,
                    distance_to_route_m: 225, distance_along_route_m: 744,
                    meeting_point: meeting, connector_path: [meeting, short], is_routed: true)
        XCTAssertEqual(p.pathToPoi, [meeting, short, p.position])
        XCTAssertEqual(GuideMath.toPoi(p, user: short).line.last, p.position)
        let exact = Poi(id: "p3", osm_id: 3, osm_type: "node", lat: 48.0019, lon: 9.01, category_id: "kiosk",
                        name: nil, opening_hours: nil, hours_week: nil, attributes: nil,
                        distance_to_route_m: 211, distance_along_route_m: 744,
                        meeting_point: meeting, connector_path: [meeting, short], is_routed: true)
        XCTAssertEqual(exact.pathToPoi, [meeting, short])
    }

    func test_compass() {
        XCTAssertEqual(GuideMath.compassKey(0), "dir.n")
        XCTAssertEqual(GuideMath.compassKey(359), "dir.n")
        XCTAssertEqual(GuideMath.compassKey(135), "dir.se")
        XCTAssertEqual(GuideMath.compassKey(-90), "dir.w")
    }
}
