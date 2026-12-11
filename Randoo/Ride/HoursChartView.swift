import SwiftUI

/// Opening hours as text and as a 7×24 bar chart, rebuilt from the web app's
/// hoursChart.ts. Display only: no "open now", no arrival time.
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
    static var todayIndex: Int { (Calendar(identifier: .gregorian).component(.weekday, from: Date()) + 5) % 7 }

    /// "Today 07:00–21:00" for lists; nil when only the raw value is known.
    static func today(_ poi: Poi) -> String? {
        guard let week = poi.hours_week, week.isUsable else { return nil }
        return String(format: String(localized: "hours.today %@"), day(week.days[todayIndex]))
    }
}

struct HoursChartView: View {
    let poi: Poi

    var body: some View {
        if let week = poi.hours_week, week.isUsable {
            VStack(alignment: .leading, spacing: 6) {
                axis
                ForEach(0..<7, id: \.self) { i in
                    row(label: String(localized: String.LocalizationValue("hours.days.\(HoursText.dayKeys[i])")),
                        segments: HoursText.clean(week.days[i]), today: i == HoursText.todayIndex)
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
        } else if let raw = poi.opening_hours?.trimmingCharacters(in: .whitespaces), !raw.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("hours.rawLabel").font(.caption).foregroundStyle(Theme.faint)
                Text(raw).font(.callout.monospaced()).textSelection(.enabled)
            }
        } else {
            Text("hours.none").foregroundStyle(Theme.faint)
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

    private func row(label: String, segments: [HoursSegment], today: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(label)
                    .font(.footnote.weight(today ? .bold : .regular))
                    .foregroundStyle(today ? Theme.text : Theme.muted)
                    .frame(width: labelWidth, alignment: .leading)
                track(segments)
            }
            Text(segments.isEmpty ? String(localized: "hours.closed") : segments.map(HoursText.segment).joined(separator: ", "))
                .font(.caption.monospacedDigit())
                .foregroundStyle(segments.isEmpty ? Theme.faint : Theme.muted)
                .padding(.leading, labelWidth + 8)
        }
    }

    private func track(_ segments: [HoursSegment]) -> some View {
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
                              ? AnyShapeStyle(LinearGradient(colors: [Theme.amber, Theme.amber.opacity(0.1)],
                                                             startPoint: .leading, endPoint: .trailing))
                              : AnyShapeStyle(Theme.amber.opacity(seg.isUnknown ? 0.4 : 1)))
                        .frame(width: max(2, w))
                        .offset(x: x)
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
