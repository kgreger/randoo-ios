import CoreLocation
import Foundation
import Observation

/// A point in the "next POIs" list, relative to where the rider is.
struct UpcomingPoi: Identifiable {
    let poi: Poi
    let categoryId: String
    /// Holiday region of the point ("DE-NW", "NL", "BE"); nil outside them.
    let region: String?
    /// Route distance from the rider to the turn-off; negative once passed,
    /// nil before the first fix.
    let toTurnoffM: Double?
    var id: String { poi.id }
}

/// The plan being ridden: geometry, the rider's route-km and the points
/// ahead. Everything here works offline.
@MainActor
@Observable
final class RideModel {
    let plan: Plan
    let route: RouteGeometry
    let waypoints: [RouteWaypoint]
    let pois: [Poi]
    /// Holiday region per point id, looked up once.
    let regions: [String: String]

    private(set) var position: RoutePosition?
    private(set) var user: LatLon?
    private(set) var speed = SpeedTracker()
    var selectedPoiId: String?
    var guidance: Guidance?

    init(plan: Plan) {
        self.plan = plan
        let gpx = GPXParser.parse(plan.routes?.gpx ?? "")
        route = RouteGeometry(segments: gpx.segments)
        waypoints = gpx.waypoints
        pois = plan.visiblePois.sorted { $0.distance_along_route_m < $1.distance_along_route_m }
        let map = RegionMap.shared
        regions = pois.reduce(into: [:]) { result, poi in result[poi.id] = map.region(at: poi.position) }
    }

    var selectedPoi: Poi? { pois.first { $0.id == selectedPoiId } }

    func update(location: CLLocation) {
        let point = LatLon(lat: location.coordinate.latitude, lon: location.coordinate.longitude)
        user = point
        speed.add(point, at: location.timestamp)
        position = route.track(point, lastAlongM: position?.alongM)
    }

    /// The current state of the guidance, nil when none is running.
    var guide: GuideState? {
        guard let guidance else { return nil }
        switch guidance.leg {
        case .toPoi: return GuideMath.toPoi(guidance.poi, user: user, route: route, riderAlongM: position?.alongM)
        case .backToRoute: return GuideMath.back(guidance.poi, mode: guidance.mode, user: user, route: route)
        }
    }

    func startGuidance(to poi: Poi, mode: ReturnMode) {
        selectedPoiId = poi.id
        guidance = Guidance(poi: poi, leg: .toPoi, mode: mode)
    }

    func startReturn() {
        guidance?.leg = .backToRoute
    }

    func endGuidance() {
        guidance = nil
    }

    /// Arrival at a point at the current pace; nil before the first fix.
    func arrival(at poi: Poi, now: Date) -> ArrivalEstimate? {
        guard let along = position?.alongM else { return nil }
        return ArrivalMath.estimate(week: poi.hours_week, distanceM: ArrivalMath.distanceM(to: poi, riderAlongM: along),
                                    averageMps: speed.averageMps, now: now,
                                    holiday: Holidays.lookup(region: regions[poi.id]))
    }

    func upcoming(aheadOnly: Bool) -> [UpcomingPoi] {
        let along = position?.alongM
        return pois.compactMap { poi in
            let delta = along.map { poi.distance_along_route_m - $0 }
            if aheadOnly, let delta, delta < 0 { return nil }
            return UpcomingPoi(poi: poi, categoryId: plan.categoryId(for: poi), region: regions[poi.id], toTurnoffM: delta)
        }
    }
}
