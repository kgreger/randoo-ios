import Foundation

/// How to get back onto the route after a point.
enum ReturnMode: String, CaseIterable, Identifiable {
    /// Exactly to where the route was left (meeting_point). Brevets, races.
    case strict
    /// The nearest route point, never further back than where it was left.
    case flexible

    var id: String { rawValue }
}

/// A running guidance: to the point, then back to the route.
struct Guidance: Equatable {
    enum Leg: Equatable { case toPoi, backToRoute }

    let poi: Poi
    var leg: Leg
    var mode: ReturnMode
}

/// What the guidance shows right now.
struct GuideState: Equatable {
    /// Distance left along the line, in metres.
    var remainingM: Double
    /// Direction to head, degrees from north; nil without a fix.
    var bearing: Double?
    /// The line still to ride, starting at the rider.
    var line: [LatLon]
    /// Straight line rather than a real path.
    var dashed: Bool
    var target: LatLon
    var arrived: Bool
}

/// The lean guidance of stage 1: no routing on the road. To the point it
/// follows the plan's connector_path; back it follows the same path reversed
/// (strict), or heads for the nearest route point ahead (flexible).
enum GuideMath {
    /// Closer than this counts as there.
    static let arrivalM = 25.0
    /// How far down the line the direction looks, so it doesn't swing on
    /// every vertex.
    static let lookAheadM = 30.0
    /// A flexible target this close to the meeting point is the meeting point.
    static let sameSpotM = 30.0

    static func pathToPoi(_ poi: Poi) -> [LatLon] { poi.pathToPoi }

    /// Off the route by less than this, the rider is still riding it.
    static let onRouteM = 50.0

    /// To the point: along the route up to the turn-off while the rider is
    /// still before it, then the point's own path. `riderAlongM` is the
    /// rider's last route-km, so the lookup stays on the current pass.
    static func toPoi(_ poi: Poi, user: LatLon?, route: RouteGeometry? = nil,
                      riderAlongM: Double? = nil) -> GuideState {
        let path = pathToPoi(poi)
        if let user, let route {
            let meetingAlong = meetingAlongM(poi, route: route)
            if let here = route.track(user, lastAlongM: riderAlongM),
               here.offM < onRouteM, meetingAlong - here.alongM > arrivalM {
                let approach = route.slice(fromAlongM: here.alongM, toAlongM: meetingAlong)
                let line = [user] + approach + path.dropFirst()
                let lookAt = route.point(atAlongM: min(meetingAlong, here.alongM + lookAheadM)) ?? poi.meeting_point
                return GuideState(remainingM: here.offM + (meetingAlong - here.alongM) + Geo.lengthM(path),
                                  bearing: Geo.bearing(user, lookAt), line: line, dashed: !poi.is_routed,
                                  target: poi.position, arrived: false)
            }
        }
        var state = follow(path, user: user, dashed: !poi.is_routed)
        if let user { state.arrived = Geo.haversineM(user, poi.position) < arrivalM }
        return state
    }

    static func back(_ poi: Poi, mode: ReturnMode, user: LatLon?, route: RouteGeometry) -> GuideState {
        let reversed = Array(pathToPoi(poi).reversed())
        let strict = { () -> GuideState in
            var state = follow(reversed, user: user, dashed: !poi.is_routed)
            if let user { state.arrived = Geo.haversineM(user, poi.meeting_point) < arrivalM }
            return state
        }
        guard mode == .flexible, let user,
              let target = flexibleTarget(poi, user: user, route: route) else { return strict() }

        let onRoute = route.track(user, lastAlongM: meetingAlongM(poi, route: route))
        let arrived = (onRoute?.offM ?? .infinity) < arrivalM
        if Geo.haversineM(target, poi.meeting_point) < sameSpotM {
            var state = strict()
            state.arrived = state.arrived || arrived
            return state
        }
        return GuideState(remainingM: Geo.haversineM(user, target), bearing: Geo.bearing(user, target),
                          line: [user, target], dashed: true, target: target, arrived: arrived)
    }

    /// The route-km of the meeting point, found near the point's own route-km
    /// so a loop doesn't put it on the other pass.
    static func meetingAlongM(_ poi: Poi, route: RouteGeometry) -> Double {
        let hint = poi.distance_along_route_m
        let range = max(0, hint - RouteGeometry.windowAheadM)...(hint + RouteGeometry.windowAheadM)
        return route.position(of: poi.meeting_point, within: range)?.alongM ?? hint
    }

    /// The route point nearest the rider, searched from the meeting point
    /// forward only.
    static func flexibleTarget(_ poi: Poi, user: LatLon, route: RouteGeometry) -> LatLon? {
        let from = meetingAlongM(poi, route: route)
        guard let hit = route.position(of: user, within: from...(from + RouteGeometry.windowAheadM)) else { return nil }
        return route.point(atAlongM: max(from, hit.alongM))
    }

    /// The rest of a line from where the rider is closest to it.
    static func follow(_ path: [LatLon], user: LatLon?, dashed: Bool) -> GuideState {
        let target = path.last!
        let line = RouteGeometry(segments: [path])
        guard let user, let here = line.position(of: user) else {
            return GuideState(remainingM: line.lengthM, bearing: nil, line: path, dashed: dashed,
                              target: target, arrived: false)
        }
        let remaining = here.offM + max(0, line.lengthM - here.alongM)
        var rest = [user]
        if let start = line.point(atAlongM: here.alongM) { rest.append(start) }
        var travelled = 0.0
        for (a, b) in zip(path, path.dropFirst()) {
            travelled += Geo.haversineM(a, b)
            if travelled > here.alongM { rest.append(b) }
        }
        let ahead = line.point(atAlongM: min(line.lengthM, here.alongM + lookAheadM)) ?? target
        let bearing = Geo.haversineM(user, ahead) > 3 ? Geo.bearing(user, ahead) : Geo.bearing(user, target)
        return GuideState(remainingM: remaining, bearing: bearing, line: rest, dashed: dashed,
                          target: target, arrived: false)
    }

    /// "north", "south-east", … as a string catalog key.
    static func compassKey(_ bearing: Double) -> String {
        let keys = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
        let index = Int(((bearing.truncatingRemainder(dividingBy: 360) + 360 + 22.5) / 45)) % 8
        return "dir.\(keys[index])"
    }
}
