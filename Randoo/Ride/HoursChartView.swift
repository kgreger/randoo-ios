import SwiftUI

/// Opening hours as text and as a 7×24 bar chart, rebuilt from the web app's
/// hoursChart.ts, with a marker for the current time on today's bar.
enum HoursText {
    static let dayMinutes = 1440
    static let dayKeys = ["mo", "tu", "we", "th", "fr", "sa", "su"]

    static func minute(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }

    /// Only segments that make sense on a day, clamped and sorted.
    static func clean(_ segments: [HoursSegment]) -> [HoursSegment] {
        segments.compactMap { seg in
            let s = max(0, min(dayMinutes, seg.s)), e = max(0, min(dayMinutes, seg.e))
            return e > s ? HoursSegment(s: s, e: e, c: seg.c, u: seg.u, oe: seg.oe) : nil
        }
        .sorted { $0.s < $1.s }
    }

    static func segment(_ seg: HoursSegment) -> String {
        var text = seg.isOpenEnd
            ? String(format: String(localized: "hours.openFrom %@"), minute(seg.s))
            : "\(minute(seg.s))–\(minute(seg.e))"
        if seg.isUnknown { text += " (\(String(localized: "hours.unclear")))" }
        if let c = seg.c, !c.isEmpty { text += " – \(c)" }
        return text
    }

    static func day(_ segments: [HoursSegment]) -> String {
        let clean = clean(segments)
        return clean.isEmpty ? String(localized: "hours.closed") : clean.map(segment).joined(separator: ", ")
    }

    /// Monday = 0, as in the stored week.
    static var todayIndex: Int { OpeningHours.weekMinute(Date()) / dayMinutes }

    /// "Today 07:00–21:00" for lists; nil when only the raw value is known.
    /// On a holiday with hours of its own, those.
    static func today(_ poi: Poi, holiday: Holiday? = nil) -> String? {
        guard let week = poi.hours_week, week.isUsable else { return nil }
        var segments = week.days[todayIndex]
        if case .segments(let own) = OpeningHours.dayHours(week, weekday: todayIndex, holiday: holiday) { segments = own }
        return String(format: String(localized: "hours.today %@"), day(segments))
    }
}

/// How a public holiday shows up for a point.
enum HolidayText {
    static func name(_ holiday: Holiday) -> String { Localized.string(holiday.key) }

    static func region(_ id: String) -> String {
        let key = "region.\(id)"
        let value = Localized.string(key)
        return value == key ? id : value
    }

    /// "Christmas Day" or, kept only in parts of the region, "Assumption
    /// (not everywhere in Bavaria)".
    static func title(_ holiday: Holiday, region: String) -> String {
        holiday.limited
            ? String(format: String(localized: "holiday.limited %@ %@"), name(holiday), self.region(region))
            : name(holiday)
    }

    /// What the point's value says about holidays.
    static func hours(_ poi: Poi) -> String {
        if let week = poi.hours_week, week.isUsable, OpeningHours.isRoundTheClock(week) {
            return String(localized: "holiday.hoursAlways")
        }
        guard let week = poi.hours_week, week.isUsable, let ph = week.ph else {
            return String(localized: "holiday.hoursUnknown")
        }
        let segments = HoursText.clean(ph)
        return segments.isEmpty
            ? String(localized: "holiday.hoursClosed")
            : String(format: String(localized: "holiday.hoursOwn %@"), HoursText.day(segments))
    }
}

struct HoursChartView: View {
    let poi: Poi
    /// Holiday region of the point; marks holidays in the coming week.
    var region: String? = nil

    var body: some View {
        if let week = poi.hours_week, week.isUsable {
            TimelineView(.everyMinute) { context in
                chart(week, now: OpeningHours.weekMinute(context.date), holidays: holidayDays(from: context.date))
            }
        } else if let raw = poi.opening_hours?.trimmingCharacters(in: .whitespaces), !raw.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("hours.rawLabel").font(.caption).foregroundStyle(Theme.faint)
                Text(raw).font(.callout.monospaced()).textSelection(.enabled)
            }
        } else {
            Text("hours.none").foregroundStyle(Theme.faint)
        }
    }

    /// Weekdays (Monday = 0) that are public holidays where the point is,
    /// today and the six days after.
    private func holidayDays(from date: Date) -> Set<Int> {
        let lookup = Holidays.lookup(region: region)
        let today = OpeningHours.weekMinute(date) / HoursText.dayMinutes
        return Set((0..<7).compactMap { offset in
            let day = Calendar.current.date(byAdding: .day, value: offset, to: date) ?? date
            return lookup(day) == nil ? nil : (today + offset) % 7
        })
    }

    private func chart(_ week: HoursWeek, now: Int, holidays: Set<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            axis
            ForEach(0..<7, id: \.self) { i in
                let today = i == now / HoursText.dayMinutes
                row(label: Localized.string("hours.days.\(HoursText.dayKeys[i])"),
                    segments: HoursText.clean(week.days[i]), today: today,
                    nowMinute: today ? now % HoursText.dayMinutes : nil, holiday: holidays.contains(i))
            }
            Divider().overlay(Theme.faint.opacity(0.4))
            holiday(week.ph)
            if week.seasonal == true {
                Text("hours.seasonal")
                    .font(.caption)
                    .foregroundStyle(Theme.amber)
            }
            Text("hours.source")
                .font(.caption2)
                .foregroundStyle(Theme.faint)
        }
    }

    private let labelWidth: CGFloat = 34

    private var axis: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: labelWidth, height: 1)
            GeometryReader { geo in
                ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                    Text("\(hour)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Theme.faint)
                        .fixedSize()
                        .position(x: geo.size.width * CGFloat(hour) / 24, y: 6)
                }
            }
            .frame(height: 12)
        }
    }

    private func row(label: String, segments: [HoursSegment], today: Bool, nowMinute: Int? = nil,
                     holiday: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    Text(label)
                        .font(.footnote.weight(today || holiday ? .bold : .regular))
                    if holiday {
                        Image(systemName: "calendar.badge.exclamationmark").font(.caption2)
                    }
                }
                .foregroundStyle(holiday ? Theme.amber : today ? Theme.coral : Theme.muted)
                .frame(width: labelWidth, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(holiday ? Text("\(label), \(String(localized: "holiday.short"))") : Text(label))
                track(segments, color: today ? Theme.coral : Theme.amber, nowMinute: nowMinute)
            }
            Text(segments.isEmpty ? String(localized: "hours.closed") : segments.map(HoursText.segment).joined(separator: ", "))
                .font(.caption.monospacedDigit())
                .foregroundStyle(segments.isEmpty ? Theme.faint : Theme.muted)
                .padding(.leading, labelWidth + 8)
        }
    }

    /// `nowMinute` draws the current time on the bar: a plain line with a
    /// dark edge so it reads on the bar as well as on the empty track. It is
    /// an overlay, so standing out above and below does not make the bar taller.
    private func track(_ segments: [HoursSegment], color: Color, nowMinute: Int? = nil) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3).fill(Theme.row)
                ForEach([6, 12, 18], id: \.self) { hour in
                    Rectangle().fill(Theme.faint.opacity(0.25))
                        .frame(width: 1)
                        .offset(x: geo.size.width * CGFloat(hour) / 24)
                }
                ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                    let x = geo.size.width * CGFloat(seg.s) / CGFloat(HoursText.dayMinutes)
                    let w = geo.size.width * CGFloat(seg.e - seg.s) / CGFloat(HoursText.dayMinutes)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(seg.isOpenEnd
                              ? AnyShapeStyle(LinearGradient(colors: [color, color.opacity(0.1)],
                                                             startPoint: .leading, endPoint: .trailing))
                              : AnyShapeStyle(color.opacity(seg.isUnknown ? 0.4 : 1)))
                        .frame(width: max(2, w))
                        .offset(x: x)
                }
            }
            .overlay(alignment: .leading) {
                if let nowMinute {
                    Capsule()
                        .fill(Theme.text)
                        .overlay(Capsule().stroke(Theme.onCoral, lineWidth: 1))
                        .frame(width: 3, height: 16)
                        .offset(x: geo.size.width * CGFloat(nowMinute) / CGFloat(HoursText.dayMinutes) - 1.5)
                }
            }
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func holiday(_ ph: [HoursSegment]?) -> some View {
        let segments = ph.map(HoursText.clean)
        if let segments, !segments.isEmpty {
            row(label: String(localized: "hours.holidayShort"), segments: segments, today: false)
        } else {
            HStack(spacing: 8) {
                Text("hours.holidayShort").font(.footnote).foregroundStyle(Theme.muted)
                    .frame(width: labelWidth, alignment: .leading)
                Text(segments == nil ? "hours.noHolidayInfo" : "hours.closed")
                    .font(.caption).foregroundStyle(Theme.faint)
            }
        }
    }
}
