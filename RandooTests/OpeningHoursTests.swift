import XCTest
@testable import Randoo

final class OpeningHoursTests: XCTestCase {
    private func seg(_ s: Int, _ e: Int, u: Bool = false, oe: Bool = false) -> HoursSegment {
        HoursSegment(s: s, e: e, c: nil, u: u ? 1 : nil, oe: oe ? 1 : nil)
    }

    private func week(_ days: [[HoursSegment]], seasonal: Bool? = nil) -> HoursWeek {
        HoursWeek(v: 1, ws: "2026-12-14", days: days, ph: nil, seasonal: seasonal)
    }

    /// Mo–Fr 07:00–12:00 and 13:00–19:00, Sa 08:00–13:00, Su closed.
    private var bakery: HoursWeek {
        let weekday = [seg(420, 720), seg(780, 1140)]
        return week([weekday, weekday, weekday, weekday, weekday, [seg(480, 780)], []])
    }

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Int { day * 1440 + hour * 60 + minute }

    func test_openWithClosingTime() {
        XCTAssertEqual(OpeningHours.state(bakery, atWeekMinute: at(0, 11, 25)), .open(closesInMin: 35))
        XCTAssertEqual(OpeningHours.state(bakery, atWeekMinute: at(5, 8)), .open(closesInMin: 300))
    }

    func test_closedWithNextOpening() {
        XCTAssertEqual(OpeningHours.state(bakery, atWeekMinute: at(0, 12, 30)), .closed(opensInMin: 30))
        XCTAssertEqual(OpeningHours.state(bakery, atWeekMinute: at(0, 6)), .closed(opensInMin: 60))
        // Saturday afternoon to Monday 07:00, across the week's end.
        XCTAssertEqual(OpeningHours.state(bakery, atWeekMinute: at(5, 14)), .closed(opensInMin: 41 * 60))
    }

    func test_edgesBelongToTheNextState() {
        XCTAssertEqual(OpeningHours.state(bakery, atWeekMinute: at(0, 7)), .open(closesInMin: 300))
        XCTAssertEqual(OpeningHours.state(bakery, atWeekMinute: at(0, 12)), .closed(opensInMin: 60))
    }

    func test_overnightRunsIntoNextDay() {
        // Fr 18:00–02:00 is stored as Fr 18:00–24:00 and Sa 00:00–02:00.
        let bar = week([[], [], [], [], [seg(1080, 1440)], [seg(0, 120)], []])
        XCTAssertEqual(OpeningHours.state(bar, atWeekMinute: at(4, 23)), .open(closesInMin: 180))
    }

    func test_sundayNightRunsIntoMonday() {
        let bar = week([[seg(0, 120)], [], [], [], [], [], [seg(1260, 1440)]])
        XCTAssertEqual(OpeningHours.state(bar, atWeekMinute: at(6, 23)), .open(closesInMin: 180))
        XCTAssertEqual(OpeningHours.state(bar, atWeekMinute: at(6, 20)), .closed(opensInMin: 60))
    }

    func test_roundTheClockNeverCloses() {
        let always = week(Array(repeating: [seg(0, 1440)], count: 7))
        XCTAssertEqual(OpeningHours.state(always, atWeekMinute: at(3, 3)), .open(closesInMin: nil))
    }

    func test_closedAllWeek() {
        XCTAssertEqual(OpeningHours.state(week(Array(repeating: [], count: 7)), atWeekMinute: 0),
                       .closed(opensInMin: nil))
    }

    func test_unknownCases() {
        XCTAssertEqual(OpeningHours.state(nil, atWeekMinute: 0), .unknown)
        XCTAssertEqual(OpeningHours.state(week([[seg(0, 1440)]]), atWeekMinute: 0), .unknown, "not 7 days")
        var seasonal = bakery.days
        seasonal[0] = [seg(0, 1440)]
        XCTAssertEqual(OpeningHours.state(week(seasonal, seasonal: true), atWeekMinute: at(0, 9)), .unknown)

        let marked = week([[seg(600, 900, u: true)], [], [], [], [], [], []])
        XCTAssertEqual(OpeningHours.state(marked, atWeekMinute: at(0, 11)), .unknown)
        let openEnd = week([[seg(660, 1440, oe: true)], [], [], [], [], [], []])
        XCTAssertEqual(OpeningHours.state(openEnd, atWeekMinute: at(0, 12)), .unknown)
        // Before an open end it is closed, and opens at its start.
        XCTAssertEqual(OpeningHours.state(openEnd, atWeekMinute: at(0, 10)), .closed(opensInMin: 60))
    }

    func test_openRunStopsBeforeAnUnclearStretch() {
        let w = week([[seg(480, 720), seg(720, 1440, oe: true)], [], [], [], [], [], []])
        XCTAssertEqual(OpeningHours.state(w, atWeekMinute: at(0, 11)), .open(closesInMin: 60))
    }

    func test_weekMinuteFromDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        // Thursday 17 Dec 2026, 14:05 CET.
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 14, minute: 5))!
        XCTAssertEqual(OpeningHours.weekMinute(date, calendar: calendar), at(3, 14, 5))
        let sunday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 23, minute: 59))!
        XCTAssertEqual(OpeningHours.weekMinute(sunday, calendar: calendar), at(6, 23, 59))
    }
}

final class ArrivalMathTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return c
    }()

    /// Every day 07:00–18:00.
    private let shop = HoursWeek(v: 1, ws: "2026-12-14",
                                 days: Array(repeating: [HoursSegment(s: 420, e: 1080, c: nil, u: nil, oe: nil)], count: 7),
                                 ph: nil, seasonal: nil)

    private func time(_ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: hour, minute: minute))!
    }

    func test_arrivesWhileOpen() {
        // 10 km at 20 km/h: 30 minutes.
        let e = ArrivalMath.estimate(week: shop, distanceM: 10_000, averageMps: 20 / 3.6, now: time(17, 0), calendar: calendar)
        XCTAssertEqual(e.arrival, time(17, 30))
        XCTAssertEqual(e.now, .open(closesInMin: 60))
        XCTAssertEqual(e.atArrival, .open(closesInMin: 30))
        XCTAssertEqual(e.requiredMps!, 10_000 / 3600, accuracy: 1e-9, "10 km in the hour left")
    }

    func test_arrivesAfterClosing() {
        let e = ArrivalMath.estimate(week: shop, distanceM: 10_000, averageMps: 20 / 3.6, now: time(17, 45), calendar: calendar)
        XCTAssertEqual(e.atArrival, .closed(opensInMin: 13 * 60 - 15))
        XCTAssertEqual(e.requiredMps! * 3.6, 40, accuracy: 1e-9, "10 km in 15 minutes")
    }

    func test_noAverageNoArrival() {
        let e = ArrivalMath.estimate(week: shop, distanceM: 5000, averageMps: nil, now: time(9, 0), calendar: calendar)
        XCTAssertNil(e.arrival)
        XCTAssertNil(e.atArrival)
        XCTAssertNotNil(e.requiredMps)
    }

    func test_noRequiredSpeedWhenClosedOrUnknown() {
        XCTAssertNil(ArrivalMath.estimate(week: shop, distanceM: 5000, averageMps: 5, now: time(19, 0), calendar: calendar).requiredMps)
        XCTAssertNil(ArrivalMath.estimate(week: nil, distanceM: 5000, averageMps: 5, now: time(9, 0), calendar: calendar).requiredMps)
    }

    func test_distanceAddsRouteAndPath() {
        let meeting = LatLon(lat: 48, lon: 9.01)
        let path = [meeting, LatLon(lat: 48.002, lon: 9.01)]
        let poi = Poi(id: "p", osm_id: nil, osm_type: nil, lat: 48.002, lon: 9.01, category_id: "bakery", name: nil,
                      opening_hours: nil, hours_week: nil, attributes: nil, distance_to_route_m: 222,
                      distance_along_route_m: 5000, meeting_point: meeting, connector_path: path, is_routed: true)
        XCTAssertEqual(ArrivalMath.distanceM(to: poi, riderAlongM: 3000), 2000 + Geo.lengthM(path), accuracy: 1e-6)
        XCTAssertEqual(ArrivalMath.distanceM(to: poi, riderAlongM: 5500), 500 + Geo.lengthM(path), accuracy: 1e-6,
                       "passed: back to the turn-off")
    }
}

final class SpeedTrackerTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    /// About 111.2 m per 0.001° of latitude.
    private let metresPerMilliDegree = Geo.haversineM(LatLon(lat: 48, lon: 9), LatLon(lat: 48.001, lon: 9))

    /// Rides north at `mps` for `seconds`, one fix per second.
    private func ride(_ tracker: inout SpeedTracker, from lat: inout Double, time: inout Date, mps: Double, seconds: Int) {
        let step = mps / metresPerMilliDegree * 0.001
        for _ in 0..<seconds {
            lat += step
            time += 1
            tracker.add(LatLon(lat: lat, lon: 9), at: time)
        }
    }

    func test_needsEnoughRiding() {
        var t = SpeedTracker(), lat = 48.0, time = start
        t.add(LatLon(lat: lat, lon: 9), at: time)
        ride(&t, from: &lat, time: &time, mps: 7, seconds: 100)
        XCTAssertNil(t.averageMps, "700 m, under 2 min")
        ride(&t, from: &lat, time: &time, mps: 7, seconds: 50)
        XCTAssertEqual(t.averageMps!, 7, accuracy: 0.01)
    }

    func test_pausesAreLeftOut() {
        var t = SpeedTracker(), lat = 48.0, time = start
        t.add(LatLon(lat: lat, lon: 9), at: time)
        ride(&t, from: &lat, time: &time, mps: 6, seconds: 300)
        // A 20 minute stop with a few metres of GPS drift.
        time += 1200
        t.add(LatLon(lat: lat + 0.00003, lon: 9), at: time)
        ride(&t, from: &lat, time: &time, mps: 6, seconds: 300)
        XCTAssertEqual(t.averageMps!, 6, accuracy: 0.05)
    }

    func test_jumpsAreLeftOut() {
        var t = SpeedTracker(), lat = 48.0, time = start
        t.add(LatLon(lat: lat, lon: 9), at: time)
        ride(&t, from: &lat, time: &time, mps: 6, seconds: 300)
        lat += 0.01
        time += 1
        t.add(LatLon(lat: lat, lon: 9), at: time)
        ride(&t, from: &lat, time: &time, mps: 6, seconds: 60)
        XCTAssertEqual(t.averageMps!, 6, accuracy: 0.05)
    }

    func test_followsRecentPace() {
        var t = SpeedTracker(), lat = 48.0, time = start
        t.add(LatLon(lat: lat, lon: 9), at: time)
        ride(&t, from: &lat, time: &time, mps: 9, seconds: 3600)
        ride(&t, from: &lat, time: &time, mps: 5, seconds: Int(SpeedTracker.windowS))
        XCTAssertEqual(t.averageMps!, 5, accuracy: 0.05, "the fast first hour has left the window")
    }

    func test_gapWhileRidingCounts() {
        var t = SpeedTracker(), lat = 48.0, time = start
        t.add(LatLon(lat: lat, lon: 9), at: time)
        // No fixes for 10 minutes (app in the background), 4 km further on.
        time += 600
        lat += 4000 / metresPerMilliDegree * 0.001
        t.add(LatLon(lat: lat, lon: 9), at: time)
        XCTAssertEqual(t.averageMps!, 4000 / 600, accuracy: 0.01)
    }
}
