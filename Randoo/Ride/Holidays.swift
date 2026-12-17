import Foundation

/// A public holiday in one region on one day.
struct Holiday: Equatable {
    /// String catalog key of its name, "holiday.<id>".
    let key: String
    /// Only part of the region keeps it (some municipalities, one city), or it
    /// is not a general day off; whether the point is affected is not known.
    let limited: Bool
}

/// Public holidays for the regions the data covers: the German states
/// (ISO 3166-2 such as "DE-NW"), the Netherlands ("NL") and Belgium ("BE").
/// Rules rather than a table, so they don't run out after a few years.
/// Berlin's one-off holidays are not included.
enum Holidays {
    /// The holiday on a date in a region, for `OpeningHours.state`; never one
    /// outside the known regions.
    static func lookup(region: String?, calendar: Calendar = .current) -> (Date) -> Holiday? {
        guard let region else { return { _ in nil } }
        return { holiday(on: $0, region: region, calendar: calendar) }
    }

    static func holiday(on date: Date, region: String, calendar: Calendar = .current) -> Holiday? {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
        return holiday(year: year, month: month, day: day, region: region)
    }

    static func holiday(year: Int, month: Int, day: Int, region: String) -> Holiday? {
        let ordinal = dayOfYear(year: year, month: month, day: day)
        let easter = easterSunday(year)
        let easterOrdinal = dayOfYear(year: year, month: easter.month, day: easter.day)
        let fromEaster = ordinal - easterOrdinal
        let country = region.prefix(2)

        func on(_ m: Int, _ d: Int) -> Bool { month == m && day == d }
        func full(_ id: String) -> Holiday { Holiday(key: "holiday.\(id)", limited: false) }
        func partial(_ id: String) -> Holiday { Holiday(key: "holiday.\(id)", limited: true) }

        switch country {
        case "DE":
            let state = String(region.dropFirst(3))
            func in_(_ states: String...) -> Bool { states.contains(state) }
            if on(1, 1) { return full("newYear") }
            if on(1, 6), in_("BW", "BY", "ST") { return full("epiphany") }
            if on(3, 8), in_("BE", "MV") { return full("womensDay") }
            if fromEaster == -2 { return full("goodFriday") }
            if fromEaster == 0, in_("BB") { return full("easterSunday") }
            if fromEaster == 1 { return full("easterMonday") }
            if on(5, 1) { return full("labourDay") }
            if fromEaster == 39 { return full("ascension") }
            if fromEaster == 49, in_("BB") { return full("whitSunday") }
            if fromEaster == 50 { return full("whitMonday") }
            if fromEaster == 60 {
                if in_("BW", "BY", "HE", "NW", "RP", "SL") { return full("corpusChristi") }
                if in_("SN", "TH") { return partial("corpusChristi") }
            }
            if on(8, 8), in_("BY") { return partial("augsburgPeace") }
            if on(8, 15) {
                if in_("SL") { return full("assumption") }
                if in_("BY") { return partial("assumption") }
            }
            if on(9, 20), in_("TH") { return full("childrensDay") }
            if on(10, 3) { return full("germanUnity") }
            if on(10, 31), in_("BB", "HB", "HH", "MV", "NI", "SN", "ST", "SH", "TH") { return full("reformation") }
            if on(11, 1), in_("BW", "BY", "NW", "RP", "SL") { return full("allSaints") }
            // Wednesday before 23 November.
            if month == 11, (16...22).contains(day), weekday(year: year, month: month, day: day) == 3, in_("SN") {
                return full("repentance")
            }
            if on(12, 25) { return full("christmas") }
            if on(12, 26) { return full("boxingDay") }
        case "NL":
            if on(1, 1) { return full("newYear") }
            if fromEaster == -2 { return partial("goodFriday") }
            if fromEaster == 0 { return full("easterSunday") }
            if fromEaster == 1 { return full("easterMonday") }
            // 27 April, or the 26th when the 27th is a Sunday.
            let kingsDay = weekday(year: year, month: 4, day: 27) == 0 ? 26 : 27
            if on(4, kingsDay) { return full("kingsDay") }
            if on(5, 5) { return partial("liberationDay") }
            if fromEaster == 39 { return full("ascension") }
            if fromEaster == 49 { return full("whitSunday") }
            if fromEaster == 50 { return full("whitMonday") }
            if on(12, 25) { return full("christmas") }
            if on(12, 26) { return full("boxingDay") }
        case "BE":
            if on(1, 1) { return full("newYear") }
            if fromEaster == 0 { return full("easterSunday") }
            if fromEaster == 1 { return full("easterMonday") }
            if on(5, 1) { return full("labourDay") }
            if fromEaster == 39 { return full("ascension") }
            if fromEaster == 49 { return full("whitSunday") }
            if fromEaster == 50 { return full("whitMonday") }
            if on(7, 21) { return full("belgianNationalDay") }
            if on(8, 15) { return full("assumption") }
            if on(11, 1) { return full("allSaints") }
            if on(11, 11) { return full("armistice") }
            if on(12, 25) { return full("christmas") }
        default:
            break
        }
        return nil
    }

    /// Gregorian Easter Sunday (the anonymous algorithm, as in Meeus).
    static func easterSunday(_ year: Int) -> (month: Int, day: Int) {
        let a = year % 19, b = year / 100, c = year % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = (h + l - 7 * m + 114) % 31 + 1
        return (month, day)
    }

    static func isLeap(_ year: Int) -> Bool { (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 }

    static func dayOfYear(year: Int, month: Int, day: Int) -> Int {
        let lengths = [31, isLeap(year) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        return lengths.prefix(month - 1).reduce(0, +) + day
    }

    /// 0 = Sunday … 6 = Saturday (Zeller-style, Gregorian).
    static func weekday(year: Int, month: Int, day: Int) -> Int {
        let t = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
        let y = month < 3 ? year - 1 : year
        return (y + y / 4 - y / 100 + y / 400 + t[month - 1] + day) % 7
    }
}
