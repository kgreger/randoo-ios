import XCTest
@testable import Randoo

final class HolidaysTests: XCTestCase {
    private func key(_ y: Int, _ m: Int, _ d: Int, _ region: String) -> String? {
        Holidays.holiday(year: y, month: m, day: d, region: region)?.key
    }

    func test_easter() {
        let cases: [(Int, Int, Int)] = [(2019, 4, 21), (2024, 3, 31), (2025, 4, 20), (2026, 4, 5), (2027, 3, 28), (2038, 4, 25)]
        for (y, m, d) in cases {
            let e = Holidays.easterSunday(y)
            XCTAssertEqual(e.month, m, "\(y)")
            XCTAssertEqual(e.day, d, "\(y)")
        }
    }

    func test_weekday() {
        XCTAssertEqual(Holidays.weekday(year: 2026, month: 12, day: 17), 4, "Thursday")
        XCTAssertEqual(Holidays.weekday(year: 2025, month: 4, day: 27), 0, "Sunday")
    }

    func test_germanNationalAndMovable2026() {
        XCTAssertEqual(key(2026, 1, 1, "DE-NW"), "holiday.newYear")
        XCTAssertEqual(key(2026, 4, 3, "DE-HH"), "holiday.goodFriday")
        XCTAssertEqual(key(2026, 4, 6, "DE-HH"), "holiday.easterMonday")
        XCTAssertEqual(key(2026, 5, 14, "DE-BE"), "holiday.ascension")
        XCTAssertEqual(key(2026, 5, 25, "DE-SN"), "holiday.whitMonday")
        XCTAssertEqual(key(2026, 10, 3, "DE-BY"), "holiday.germanUnity")
        XCTAssertEqual(key(2026, 12, 25, "DE-NW"), "holiday.christmas")
        XCTAssertEqual(key(2026, 12, 26, "DE-NW"), "holiday.boxingDay")
        XCTAssertNil(key(2026, 12, 24, "DE-NW"))
        XCTAssertNil(key(2026, 4, 5, "DE-NW"), "Easter Sunday is only listed in Brandenburg")
        XCTAssertEqual(key(2026, 4, 5, "DE-BB"), "holiday.easterSunday")
    }

    func test_germanStateHolidays() {
        XCTAssertEqual(key(2026, 6, 4, "DE-NW"), "holiday.corpusChristi")
        XCTAssertNil(key(2026, 6, 4, "DE-NI"))
        XCTAssertEqual(Holidays.holiday(year: 2026, month: 6, day: 4, region: "DE-SN")?.limited, true)
        XCTAssertEqual(key(2026, 11, 1, "DE-BW"), "holiday.allSaints")
        XCTAssertNil(key(2026, 11, 1, "DE-HE"))
        XCTAssertEqual(key(2026, 10, 31, "DE-NI"), "holiday.reformation")
        XCTAssertNil(key(2026, 10, 31, "DE-NW"))
        XCTAssertEqual(key(2026, 11, 18, "DE-SN"), "holiday.repentance")
        XCTAssertNil(key(2026, 11, 18, "DE-BY"))
        XCTAssertNil(key(2026, 11, 11, "DE-SN"))
        XCTAssertEqual(key(2026, 3, 8, "DE-BE"), "holiday.womensDay")
        XCTAssertEqual(key(2026, 9, 20, "DE-TH"), "holiday.childrensDay")
        XCTAssertEqual(key(2026, 8, 15, "DE-SL"), "holiday.assumption")
        XCTAssertEqual(Holidays.holiday(year: 2026, month: 8, day: 15, region: "DE-BY")?.limited, true)
        XCTAssertNil(key(2026, 8, 15, "DE-NW"))
    }

    func test_netherlands() {
        XCTAssertEqual(key(2026, 4, 27, "NL"), "holiday.kingsDay")
        XCTAssertEqual(key(2025, 4, 26, "NL"), "holiday.kingsDay", "27 April 2025 was a Sunday")
        XCTAssertNil(key(2025, 4, 27, "NL"))
        XCTAssertEqual(Holidays.holiday(year: 2026, month: 5, day: 5, region: "NL")?.limited, true)
        XCTAssertEqual(key(2026, 12, 26, "NL"), "holiday.boxingDay")
        XCTAssertNil(key(2026, 5, 1, "NL"))
    }

    func test_belgium() {
        XCTAssertEqual(key(2026, 7, 21, "BE"), "holiday.belgianNationalDay")
        XCTAssertEqual(key(2026, 11, 11, "BE"), "holiday.armistice")
        XCTAssertNil(key(2026, 12, 26, "BE"))
    }

    func test_unknownRegion() {
        XCTAssertNil(key(2026, 12, 25, "FR"))
    }
}

final class HolidayOpeningTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return c
    }()

    private func week(ph: [HoursSegment]?) -> HoursWeek {
        HoursWeek(v: 1, ws: "2026-12-14",
                  days: Array(repeating: [HoursSegment(s: 480, e: 1080, c: nil, u: nil, oe: nil)], count: 7),
                  ph: ph, seasonal: nil)
    }

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func holiday(_ date: Date) -> Holiday? { Holidays.holiday(on: date, region: "DE-NW", calendar: calendar) }

    func test_holidayWithoutInfoIsUnknown() {
        XCTAssertEqual(OpeningHours.state(week(ph: nil), at: date(25, 10), calendar: calendar, holiday: holiday), .unknown)
        XCTAssertEqual(OpeningHours.state(week(ph: nil), at: date(23, 10), calendar: calendar, holiday: holiday),
                       .open(closesInMin: 480))
    }

    func test_holidayClosed() {
        // Closed on holidays: on the 24th after 18:00 the next opening is the 27th.
        XCTAssertEqual(OpeningHours.state(week(ph: []), at: date(25, 10), calendar: calendar, holiday: holiday),
                       .closed(opensInMin: 46 * 60))
        XCTAssertEqual(OpeningHours.state(week(ph: []), at: date(24, 19), calendar: calendar, holiday: holiday),
                       .closed(opensInMin: 61 * 60))
    }

    func test_holidayOwnHours() {
        let ph = [HoursSegment(s: 600, e: 840, c: nil, u: nil, oe: nil)]
        XCTAssertEqual(OpeningHours.state(week(ph: ph), at: date(25, 11), calendar: calendar, holiday: holiday),
                       .open(closesInMin: 180))
    }

    func test_nextOpeningAfterUnknownHolidayIsNotKnown() {
        XCTAssertEqual(OpeningHours.state(week(ph: nil), at: date(24, 19), calendar: calendar, holiday: holiday),
                       .closed(opensInMin: nil))
    }

    func test_limitedHolidayWithSameHoursKeepsThem() {
        let limited = { (_: Date) in Holiday(key: "holiday.assumption", limited: true) }
        let regular = [HoursSegment(s: 480, e: 1080, c: nil, u: nil, oe: nil)]
        XCTAssertEqual(OpeningHours.state(week(ph: regular), at: date(23, 10), calendar: calendar, holiday: limited),
                       .open(closesInMin: 480))
        XCTAssertEqual(OpeningHours.state(week(ph: []), at: date(23, 10), calendar: calendar, holiday: limited), .unknown)
    }
}

final class RegionMapTests: XCTestCase {
    func test_bundledRegions() {
        let map = RegionMap.shared
        XCTAssertEqual(map.regions.count, 18)
        XCTAssertEqual(map.region(at: LatLon(lat: 50.9375, lon: 6.9603)), "DE-NW", "Köln")
        XCTAssertEqual(map.region(at: LatLon(lat: 52.3731, lon: 4.8922)), "NL", "Amsterdam")
        XCTAssertEqual(map.region(at: LatLon(lat: 50.8467, lon: 4.3525)), "BE", "Brussels")
        XCTAssertEqual(map.region(at: LatLon(lat: 53.0793, lon: 8.8017)), "DE-HB", "Bremen, not Lower Saxony around it")
        XCTAssertEqual(map.region(at: LatLon(lat: 52.5163, lon: 13.3777)), "DE-BE", "Berlin, not Brandenburg")
        XCTAssertEqual(map.region(at: LatLon(lat: 48.1374, lon: 11.5755)), "DE-BY", "München")
        XCTAssertEqual(map.region(at: LatLon(lat: 51.3397, lon: 12.3731)), "DE-SN", "Leipzig")
        XCTAssertEqual(map.region(at: LatLon(lat: 52.0907, lon: 5.1214)), "NL", "Utrecht")
        XCTAssertNil(map.region(at: LatLon(lat: 48.8566, lon: 2.3522)), "Paris")
    }
}

final class RoundTheClockHolidayTests: XCTestCase {
    func test_roundTheClockIgnoresHolidays() {
        let always = HoursWeek(v: 1, ws: "2026-12-14",
                               days: Array(repeating: [HoursSegment(s: 0, e: 1440, c: nil, u: nil, oe: nil)], count: 7),
                               ph: nil, seasonal: nil)
        let christmas = Holiday(key: "holiday.christmas", limited: false)
        XCTAssertEqual(OpeningHours.dayHours(always, weekday: 4, holiday: christmas), .segments(always.days[4]))
    }
}
