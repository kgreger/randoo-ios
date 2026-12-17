import Foundation

/// Whether a point is open at one moment, read from its parsed week.
enum OpenState: Equatable {
    /// Open. `closesInMin`: minutes until the known end; nil when it never
    /// closes during the week.
    case open(closesInMin: Int?)
    /// Closed. `opensInMin`: minutes until the next known opening; nil when
    /// none follows within the week.
    case closed(opensInMin: Int?)
    /// Can't say: no parsed week, a value that changes over the year, or a
    /// stretch the value leaves unknown or open-ended ("11:00+").
    case unknown
}

/// "Open now?" from `hours_week`. The week repeats, so a moment is a minute
/// of the week (Monday 00:00 = 0) and a stretch over Sunday midnight carries
/// on into Monday. Public holidays are not taken into account: the app knows
/// what the value says for one, but not which day is one.
enum OpeningHours {
    static let dayMinutes = 1440
    static let weekMinutes = 7 * dayMinutes

    /// Minute of the week in the calendar's time zone, Monday 00:00 = 0.
    static func weekMinute(_ date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        let day = ((parts.weekday ?? 2) + 5) % 7
        return day * dayMinutes + (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    /// The state at a date, read in the calendar's time zone.
    static func state(_ week: HoursWeek?, at date: Date, calendar: Calendar = .current) -> OpenState {
        state(week, atWeekMinute: weekMinute(date, calendar: calendar))
    }

    static func state(_ week: HoursWeek?, atWeekMinute minute: Int) -> OpenState {
        guard let week, week.isUsable, week.seasonal != true else { return .unknown }
        let stretches = self.stretches(week)
        let t = ((minute % weekMinutes) + weekMinutes) % weekMinutes

        let here = stretches.filter { $0.contains(t) }
        if here.isEmpty {
            // An open end has a known start, so it counts as an opening.
            let opens = stretches.filter { !$0.unknown }.map { ($0.start - t + weekMinutes) % weekMinutes }.min()
            return .closed(opensInMin: opens)
        }
        if here.contains(where: \.unclear) { return .unknown }

        // Walk on through stretches that follow without a gap.
        var end = t
        while end - t < weekMinutes {
            let at = end % weekMinutes
            guard let next = stretches.filter({ !$0.unclear && $0.contains(at) }).max(by: { $0.end < $1.end }) else { break }
            end += next.end - at
        }
        return .open(closesInMin: end - t < weekMinutes ? end - t : nil)
    }

    /// One open (or unclear) stretch in minutes of the week.
    struct Stretch: Equatable {
        let start: Int
        let end: Int
        /// The value leaves the state unknown here.
        let unknown: Bool
        /// Open from `start` with no known closing time; `end` is only midnight.
        let openEnd: Bool

        var unclear: Bool { unknown || openEnd }

        func contains(_ minute: Int) -> Bool { start <= minute && minute < end }
    }

    static func stretches(_ week: HoursWeek) -> [Stretch] {
        week.days.enumerated().flatMap { day, segments in
            HoursText.clean(segments).map {
                Stretch(start: day * dayMinutes + $0.s, end: day * dayMinutes + $0.e,
                        unknown: $0.isUnknown, openEnd: $0.isOpenEnd)
            }
        }
    }
}

/// When the rider gets to a point at the current pace, and what pace it
/// takes to get there before it closes.
struct ArrivalEstimate: Equatable {
    /// Distance still to ride: along the route to the turn-off, then the
    /// point's own path.
    let distanceM: Double
    let now: OpenState
    /// nil until the ride has a usable average.
    let arrival: Date?
    let atArrival: OpenState?
    /// Average needed to get there before it closes; nil unless it is open
    /// now with a known closing time.
    let requiredMps: Double?
}

enum ArrivalMath {
    /// Above this a required average is not worth showing as a number.
    static let reachableMps = 45 / 3.6

    static func estimate(week: HoursWeek?, distanceM: Double, averageMps: Double?,
                         now: Date, calendar: Calendar = .current) -> ArrivalEstimate {
        let state = OpeningHours.state(week, at: now, calendar: calendar)
        var arrival: Date?
        var atArrival: OpenState?
        if let averageMps, averageMps > 0 {
            let date = now.addingTimeInterval(distanceM / averageMps)
            arrival = date
            atArrival = OpeningHours.state(week, at: date, calendar: calendar)
        }
        var required: Double?
        if case .open(let closesIn?) = state, closesIn > 0 {
            required = distanceM / Double(closesIn * 60)
        }
        return ArrivalEstimate(distanceM: distanceM, now: state, arrival: arrival,
                               atArrival: atArrival, requiredMps: required)
    }

    /// Distance from the rider's route-km to the point: the route stretch to
    /// the turn-off (back to it once passed), then the path to the point.
    static func distanceM(to poi: Poi, riderAlongM: Double) -> Double {
        abs(poi.distance_along_route_m - riderAlongM) + Geo.lengthM(poi.pathToPoi)
    }
}

/// The rider's average speed while moving, over the most recent stretch of
/// the ride. Pauses (standing, too slow to be riding) and GPS jumps are left
/// out, so a coffee stop does not drag the estimate down and the estimate
/// follows hills, wind and tiredness rather than the morning's pace.
struct SpeedTracker {
    /// How much moving time the average covers.
    static let windowS: TimeInterval = 30 * 60
    /// Slower than this between two fixes counts as a pause (about 4 km/h).
    static let pauseBelowMps = 1.1
    /// Faster than this is a GPS jump or a train, not riding (90 km/h).
    static let jumpAboveMps = 25.0
    /// No average before this much riding.
    static let minMovingS: TimeInterval = 2 * 60
    static let minDistanceM = 1000.0

    private struct Step {
        let distanceM: Double
        let seconds: TimeInterval
    }

    private var last: (point: LatLon, time: Date)?
    private var steps: [Step] = []

    mutating func add(_ point: LatLon, at time: Date) {
        defer { if time >= (last?.time ?? .distantPast) { last = (point, time) } }
        guard let last else { return }
        let seconds = time.timeIntervalSince(last.time)
        guard seconds > 0 else { return }
        let distance = Geo.haversineM(last.point, point)
        let speed = distance / seconds
        guard speed >= Self.pauseBelowMps, speed <= Self.jumpAboveMps else { return }
        steps.append(Step(distanceM: distance, seconds: seconds))
        var total = steps.reduce(0) { $0 + $1.seconds }
        while let first = steps.first, total - first.seconds >= Self.windowS {
            total -= first.seconds
            steps.removeFirst()
        }
    }

    /// Metres per second, nil until there is enough riding to go by.
    var averageMps: Double? {
        let seconds = steps.reduce(0) { $0 + $1.seconds }
        let distance = steps.reduce(0) { $0 + $1.distanceM }
        guard seconds >= Self.minMovingS, distance >= Self.minDistanceM else { return nil }
        return distance / seconds
    }
}
