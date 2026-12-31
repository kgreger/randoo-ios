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

/// "Open now?" from `hours_week`. The state is read from the coming days in
/// order, today first and a week ahead, so a stretch over midnight carries on
/// into the next day and a public holiday on one of those days uses what the
/// value says for holidays (`ph`).
enum OpeningHours {
    static let dayMinutes = 1440
    static let weekMinutes = 7 * dayMinutes
    /// Today and a full week after it, so a next opening a week out is found.
    static let lookaheadDays = 8

    /// The hours of one calendar day.
    enum DayHours: Equatable {
        case segments([HoursSegment])
        /// A holiday the value says nothing usable about.
        case unknown
    }

    /// Minute of the week in the calendar's time zone, Monday 00:00 = 0.
    static func weekMinute(_ date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        let day = ((parts.weekday ?? 2) + 5) % 7
        return day * dayMinutes + (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    /// The hours that apply on a day: the weekday's, or on a public holiday
    /// the value's own holiday hours. A holiday the value says nothing about,
    /// or one only part of the region keeps, leaves the day unknown, unless
    /// the holiday hours are the weekday's anyway. Round the clock ("24/7")
    /// includes holidays.
    static func dayHours(_ week: HoursWeek, weekday: Int, holiday: Holiday?) -> DayHours {
        let regular = week.days[weekday]
        guard let holiday, !isRoundTheClock(week) else { return .segments(regular) }
        guard let ph = week.ph else { return .unknown }
        if HoursText.clean(ph) == HoursText.clean(regular) { return .segments(regular) }
        return holiday.limited ? .unknown : .segments(ph)
    }

    /// Open all day every day, with nothing unclear.
    static func isRoundTheClock(_ week: HoursWeek) -> Bool {
        week.days.allSatisfy { day in
            let clean = HoursText.clean(day)
            return clean.count == 1 && clean[0].s == 0 && clean[0].e == dayMinutes && !clean[0].isUnknown && !clean[0].isOpenEnd
        }
    }

    /// Whether a point earns the "24/7" badge, same rules as the web app's
    /// alwaysOpen.ts: from the parsed week where there is one, else only when
    /// the value as mapped says so in its plainest forms. Seasonal hours and
    /// hours with a comment ("by appointment") do not count.
    static func isAlwaysOpen(_ poi: Poi) -> Bool {
        if let week = poi.hours_week {
            return week.isUsable && week.seasonal != true
                && week.days.allSatisfy(coversDay) && (week.ph.map(coversDay) ?? true)
        }
        let raw = poi.opening_hours?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return ["24/7", "Mo-Su 00:00-24:00", "00:00-24:00"].contains(raw)
    }

    /// Whether plainly open segments leave no minute of the day out.
    private static func coversDay(_ segments: [HoursSegment]) -> Bool {
        var until = 0
        for segment in HoursText.clean(segments) {
            let plain = !segment.isUnknown && !segment.isOpenEnd && (segment.c ?? "").isEmpty
            guard plain, segment.s <= until else { break }
            until = max(until, segment.e)
        }
        return until >= dayMinutes
    }

    /// The state at a date, read in the calendar's time zone. `holiday` tells
    /// whether a day is a public holiday where the point is.
    static func state(_ week: HoursWeek?, at date: Date, calendar: Calendar = .current,
                      holiday: (Date) -> Holiday? = { _ in nil }) -> OpenState {
        guard let week, week.isUsable, week.seasonal != true else { return .unknown }
        let minute = weekMinute(date, calendar: calendar)
        let today = minute / dayMinutes
        let midday = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        let days = (0..<lookaheadDays).map { offset -> DayHours in
            let day = calendar.date(byAdding: .day, value: offset, to: midday) ?? midday
            return dayHours(week, weekday: (today + offset) % 7, holiday: holiday(day))
        }
        return state(days: days, minute: minute % dayMinutes)
    }

    /// The state at a minute of the week, without holidays.
    static func state(_ week: HoursWeek?, atWeekMinute minute: Int) -> OpenState {
        guard let week, week.isUsable, week.seasonal != true else { return .unknown }
        let t = ((minute % weekMinutes) + weekMinutes) % weekMinutes
        let today = t / dayMinutes
        let days = (0..<lookaheadDays).map { DayHours.segments(week.days[(today + $0) % 7]) }
        return state(days: days, minute: t % dayMinutes)
    }

    /// `days[0]` is today, `minute` the minute of today.
    static func state(days: [DayHours], minute t: Int) -> OpenState {
        let stretches = self.stretches(days)
        let here = stretches.filter { $0.contains(t) }
        if here.isEmpty {
            // An open end has a known start, so it counts as an opening; an
            // unknown stretch first means the next opening is not known.
            guard let next = stretches.filter({ $0.start > t }).min(by: { $0.start < $1.start }),
                  !next.unknown else { return .closed(opensInMin: nil) }
            return .closed(opensInMin: next.start - t)
        }
        if here.contains(where: \.unclear) { return .unknown }

        // Walk on through stretches that follow without a gap.
        var end = t
        while let next = stretches.filter({ !$0.unclear && $0.contains(end) }).max(by: { $0.end < $1.end }) {
            end = next.end
        }
        return .open(closesInMin: end - t >= weekMinutes ? nil : end - t)
    }

    /// One open (or unclear) stretch in minutes from the start of today.
    struct Stretch: Equatable {
        let start: Int
        let end: Int
        /// The value, or a holiday it says nothing about, leaves the state
        /// unknown here.
        let unknown: Bool
        /// Open from `start` with no known closing time; `end` is only midnight.
        let openEnd: Bool

        var unclear: Bool { unknown || openEnd }

        func contains(_ minute: Int) -> Bool { start <= minute && minute < end }
    }

    static func stretches(_ days: [DayHours]) -> [Stretch] {
        days.enumerated().flatMap { day, hours -> [Stretch] in
            let base = day * dayMinutes
            switch hours {
            case .unknown:
                return [Stretch(start: base, end: base + dayMinutes, unknown: true, openEnd: false)]
            case .segments(let segments):
                return HoursText.clean(segments).map {
                    Stretch(start: base + $0.s, end: base + $0.e, unknown: $0.isUnknown, openEnd: $0.isOpenEnd)
                }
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
                         now: Date, calendar: Calendar = .current,
                         holiday: (Date) -> Holiday? = { _ in nil }) -> ArrivalEstimate {
        let state = OpeningHours.state(week, at: now, calendar: calendar, holiday: holiday)
        var arrival: Date?
        var atArrival: OpenState?
        if let averageMps, averageMps > 0 {
            let date = now.addingTimeInterval(distanceM / averageMps)
            arrival = date
            atArrival = OpeningHours.state(week, at: date, calendar: calendar, holiday: holiday)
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
