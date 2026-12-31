import Foundation

/// Where a point falls on the route: metres along it from the start and how
/// far the point is from the nearest stretch.
struct RoutePosition: Equatable {
    var alongM: Double
    var offM: Double
}

enum Geo {
    static let earthRadiusM = 6_371_000.0

    static func haversineM(_ a: LatLon, _ b: LatLon) -> Double {
        let dLat = (b.lat - a.lat) * .pi / 180
        let dLon = (b.lon - a.lon) * .pi / 180
        let s = pow(sin(dLat / 2), 2)
            + cos(a.lat * .pi / 180) * cos(b.lat * .pi / 180) * pow(sin(dLon / 2), 2)
        return 2 * earthRadiusM * asin(min(1, sqrt(s)))
    }

    /// Initial bearing from a to b in degrees, 0 = north.
    static func bearing(_ a: LatLon, _ b: LatLon) -> Double {
        let φ1 = a.lat * .pi / 180, φ2 = b.lat * .pi / 180
        let Δλ = (b.lon - a.lon) * .pi / 180
        let y = sin(Δλ) * cos(φ2)
        let x = cos(φ1) * sin(φ2) - sin(φ1) * cos(φ2) * cos(Δλ)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }

    static func lengthM(_ line: [LatLon]) -> Double {
        zip(line, line.dropFirst()).reduce(0) { $0 + haversineM($1.0, $1.1) }
    }
}

/// The route as segments with route-km precomputed per vertex, so position
/// lookups can be limited to a window around the last known route-km.
struct RouteGeometry {
    let segments: [[LatLon]]
    /// alongStart[s][i]: route-km in metres at vertex i of segment s.
    private let alongStart: [[Double]]
    let lengthM: Double

    /// How far ahead of the last known route-km the next fix may land.
    static let windowAheadM = 5_000.0
    /// How far behind it, for GPS noise and a short turn back.
    static let windowBehindM = 500.0

    /// Further than this from the window, the rider may be elsewhere on the
    /// route, for example after a first fix at home.
    static let windowLostOffM = 250.0
    /// Only this close to the route does a match outside the window count.
    static let rejoinOffM = 50.0

    init(segments: [[LatLon]]) {
        self.segments = segments
        var travelled = 0.0
        var starts: [[Double]] = []
        for segment in segments {
            var row: [Double] = []
            row.reserveCapacity(segment.count)
            for (i, p) in segment.enumerated() {
                if i > 0 { travelled += Geo.haversineM(segment[i - 1], p) }
                row.append(travelled)
            }
            starts.append(row)
        }
        alongStart = starts
        lengthM = travelled
    }

    /// Same result as positionOnRoute in the web app (geo.ts) when `range` is
    /// nil. With a range, only edges overlapping it are considered.
    func position(of point: LatLon, within range: ClosedRange<Double>? = nil) -> RoutePosition? {
        let metresPerDegLat = Double.pi / 180 * Geo.earthRadiusM
        let metresPerDegLon = metresPerDegLat * cos(point.lat * .pi / 180)
        func xy(_ p: LatLon) -> (Double, Double) {
            ((p.lon - point.lon) * metresPerDegLon, (p.lat - point.lat) * metresPerDegLat)
        }

        var best: RoutePosition?
        for (s, segment) in segments.enumerated() where segment.count > 1 {
            let starts = alongStart[s]
            if let range, starts.last! < range.lowerBound || starts.first! > range.upperBound { continue }
            for i in 1..<segment.count {
                let edgeStart = starts[i - 1], edgeEnd = starts[i]
                if let range, edgeEnd < range.lowerBound || edgeStart > range.upperBound { continue }
                let (ax, ay) = xy(segment[i - 1])
                let (bx, by) = xy(segment[i])
                let dx = bx - ax, dy = by - ay
                let lengthSq = dx * dx + dy * dy
                let t = lengthSq == 0 ? 0 : max(0, min(1, -(ax * dx + ay * dy) / lengthSq))
                let off = hypot(ax + t * dx, ay + t * dy)
                if off < (best?.offM ?? .infinity) {
                    best = RoutePosition(alongM: edgeStart + t * (edgeEnd - edgeStart), offM: off)
                }
            }
        }
        return best
    }

    /// The position for a new fix: the whole route on the first fix, else
    /// only the window around the last route-km, so loops and crossings
    /// don't make the position jump to another pass. Away from the window, a
    /// clear match elsewhere on the route wins.
    func track(_ point: LatLon, lastAlongM: Double?) -> RoutePosition? {
        guard let last = lastAlongM else { return position(of: point) }
        let range = max(0, last - Self.windowBehindM)...(last + Self.windowAheadM)
        let near = position(of: point, within: range)
        if let near, near.offM <= Self.windowLostOffM { return near }
        let whole = position(of: point)
        if let whole, whole.offM < Self.rejoinOffM { return whole }
        return near ?? whole
    }

    /// The route between two route-km, as one line. Segment breaks inside the
    /// stretch are bridged, which only matters for display.
    func slice(fromAlongM start: Double, toAlongM end: Double) -> [LatLon] {
        guard end > start, let first = point(atAlongM: start), let last = point(atAlongM: end) else { return [] }
        var line = [first]
        for (s, segment) in segments.enumerated() {
            for (i, p) in segment.enumerated() where alongStart[s][i] > start && alongStart[s][i] < end {
                line.append(p)
            }
        }
        line.append(last)
        return line
    }

    /// The route point at a given route-km.
    func point(atAlongM target: Double) -> LatLon? {
        for (s, segment) in segments.enumerated() {
            let starts = alongStart[s]
            guard let last = starts.last, target <= last, segment.count > 1 else { continue }
            for i in 1..<segment.count where starts[i] >= target {
                let span = starts[i] - starts[i - 1]
                let t = span == 0 ? 0 : max(0, (target - starts[i - 1]) / span)
                let a = segment[i - 1], b = segment[i]
                return LatLon(lat: a.lat + t * (b.lat - a.lat), lon: a.lon + t * (b.lon - a.lon))
            }
        }
        return segments.last?.last
    }
}
