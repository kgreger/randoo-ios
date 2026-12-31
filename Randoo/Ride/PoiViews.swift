import SwiftUI

/// The "next POIs" list in the ride sheet.
struct NextPoisList: View {
    let ride: RideModel
    @Binding var aheadOnly: Bool
    var onSelect: (Poi) -> Void

    var body: some View {
        let items = ride.upcoming(aheadOnly: aheadOnly)
        List {
            if items.isEmpty {
                Text(aheadOnly ? "ride.noneAhead" : "ride.noPois")
                    .foregroundStyle(Theme.muted)
                    .listRowBackground(Theme.row)
            }
            ForEach(items) { item in
                Button { onSelect(item.poi) } label: { PoiRow(item: item) }
                    .listRowBackground(Theme.row)
            }
        }
        .scrollContentBackground(.hidden)
        .listSectionSpacing(.compact)
        .contentMargins(.top, 4, for: .scrollContent)
        .background(Theme.sheetSolid)
        .toolbarBackground(Theme.sheetSolid, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            Picker("ride.filter", selection: $aheadOnly) {
                Text("ride.ahead").tag(true)
                Text("ride.all").tag(false)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
            .background(Theme.sheetSolid)
        }
    }
}

struct PoiRow: View {
    let item: UpcomingPoi

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: Categories.symbol(item.categoryId))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.amber)
                .frame(width: 36, height: 36)
                .background(Theme.onCoral, in: Circle())
                .overlay(alignment: .bottomTrailing) {
                    TimelineView(.everyMinute) { context in
                        OpenStateBadge(state: OpeningHours.state(item.poi.hours_week, at: context.date,
                                                                 holiday: Holidays.lookup(region: item.region)))
                    }
                    .offset(x: 4, y: 4)
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(item.poi.name ?? Categories.name(item.categoryId))
                    .font(Theme.title(17, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text("km \(DistanceText.km(item.poi.distance_along_route_m))")
                    Text("·")
                    Text("ride.offRoute \(DistanceText.short(item.poi.distance_to_route_m))")
                }
                .font(.caption)
                .foregroundStyle(Theme.muted)
                let holiday = Holidays.lookup(region: item.region)(Date())
                if OpeningHours.isAlwaysOpen(item.poi) {
                    PoiBadge(key: PoiBadges.alwaysOpen)
                } else if let today = HoursText.today(item.poi, holiday: holiday) {
                    Text(today).font(.caption).foregroundStyle(Theme.faint).lineLimit(1)
                }
                if let holiday, let region = item.region {
                    // The badge on the icon already says what it means for the hours.
                    HStack(spacing: 4) {
                        Image(systemName: "calendar.badge.exclamationmark").imageScale(.small)
                        Text(HolidayText.title(holiday, region: region))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.amber)
                    .lineLimit(1)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("\(String(localized: "holiday.short")): \(HolidayText.title(holiday, region: region)), \(HolidayText.hours(item.poi))"))
                }
            }
            Spacer(minLength: 8)
            if let delta = item.toTurnoffM {
                Text(delta < 0 ? "−" + DistanceText.short(-delta) : DistanceText.short(delta))
                    .font(Theme.number(20))
                    .foregroundStyle(delta < 0 ? Theme.faint : Theme.text)
            }
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

/// One short note about a point, green when it is open around the clock.
struct PoiBadge: View {
    let key: String

    var body: some View {
        let color = key == PoiBadges.alwaysOpen ? Theme.open : Theme.amber
        Text(Localized.string(key))
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }
}

/// Details for one point: how far to the turn-off, how far off the route,
/// whether the path is routed, and the opening hours.
struct PoiDetailView: View {
    let ride: RideModel
    let poi: Poi
    var onGo: (ReturnMode) -> Void

    /// Strict is the default, so a brevet never cuts a corner by accident.
    @AppStorage("returnMode") private var returnMode: ReturnMode = .strict

    var body: some View {
        let categoryId = ride.plan.categoryId(for: poi)
        let toTurnoff = ride.position.map { poi.distance_along_route_m - $0.alongM }
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: Categories.symbol(categoryId))
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.amber)
                        .frame(width: 48, height: 48)
                        .background(Theme.onCoral, in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(poi.name ?? Categories.name(categoryId))
                            .font(Theme.title(22))
                        Text(Categories.name(categoryId))
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                        let badges = PoiBadges.keys(for: poi, categoryId: categoryId)
                        if !badges.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(badges, id: \.self) { key in
                                    PoiBadge(key: key)
                                }
                            }
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 16))
            }
            holidayBanner(now: Date())
            Section {
                HStack(alignment: .top) {
                    metric("poi.toTurnoff",
                           value: toTurnoff.map { $0 < 0 ? "−" + DistanceText.short(-$0) : DistanceText.short($0) }
                               ?? "km \(DistanceText.km(poi.distance_along_route_m))")
                    metric("poi.offRoute", value: DistanceText.short(poi.distance_to_route_m))
                    metric("poi.path", value: String(localized: poi.is_routed ? "poi.routed" : "poi.straight"))
                }
                .listRowBackground(Theme.row)
            }
            Section {
                Picker("poi.returnMode", selection: $returnMode) {
                    Text("poi.strict").tag(ReturnMode.strict)
                    Text("poi.flexible").tag(ReturnMode.flexible)
                }
                .pickerStyle(.segmented)
                Text(returnMode == .strict ? "poi.strictHint" : "poi.flexibleHint")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                Button { onGo(returnMode) } label: {
                    Label("poi.go", systemImage: "arrow.turn.up.right")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.onCoral)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } header: {
                Text("poi.returnMode")
            }
            .listRowBackground(Theme.row)

            if ride.position != nil {
                Section("arrival.title") {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        if let estimate = ride.arrival(at: poi, now: context.date) {
                            ArrivalView(estimate: estimate, now: context.date)
                        }
                    }
                    .listRowBackground(Theme.row)
                }
            }

            Section("hours.title") {
                HoursChartView(poi: poi, region: ride.regions[poi.id])
                    .padding(.vertical, 4)
                    .listRowBackground(Theme.row)
            }
        }
        .scrollContentBackground(.hidden)
        .listSectionSpacing(.compact)
        .contentMargins(.top, 0, for: .scrollContent)
        .background(Theme.sheetSolid)
        .toolbarBackground(Theme.sheetSolid, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A public holiday where the point is, today or on the day of arrival.
    @ViewBuilder
    private func holidayBanner(now: Date) -> some View {
        let region = ride.regions[poi.id]
        let lookup = Holidays.lookup(region: region)
        let arrival = ride.arrival(at: poi, now: now)?.arrival
        if let region {
            if let holiday = lookup(now) {
                HolidayBanner(holiday: holiday, region: region, poi: poi, onArrival: false)
            } else if let arrival, !Calendar.current.isDate(arrival, inSameDayAs: now), let holiday = lookup(arrival) {
                HolidayBanner(holiday: holiday, region: region, poi: poi, onArrival: true)
            }
        }
    }

    private func metric(_ title: LocalizedStringKey, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(Theme.number(19)).foregroundStyle(Theme.text)
                .minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Open, closed or unknown as a small mark on a point's icon. Each state has
/// its own shape, so it does not rely on colour alone.
struct OpenStateBadge: View {
    let state: OpenState

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .bold))
            .symbolRenderingMode(.palette)
            .foregroundStyle(Theme.onCoral, color)
            .background(Circle().fill(Theme.onCoral).padding(-1.5))
            .accessibilityLabel(Text(label))
    }

    private var symbol: String {
        switch state {
        case .open: "checkmark.circle.fill"
        case .closed: "xmark.circle.fill"
        case .unknown: "questionmark.circle.fill"
        }
    }

    private var color: Color {
        switch state {
        case .open: Theme.open
        case .closed: Theme.closed
        case .unknown: Theme.faint.opacity(0.7)
        }
    }

    private var label: LocalizedStringKey {
        switch state {
        case .open: "status.open"
        case .closed: "status.closed"
        case .unknown: "status.unknown"
        }
    }
}

/// "Open now?" and "still open when I get there?" in the point's details.
struct ArrivalView: View {
    let estimate: ArrivalEstimate
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                OpenStateBadge(state: estimate.now)
                Text(nowText).font(.subheadline).foregroundStyle(Theme.text)
            }
            if let arrival = estimate.arrival {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(String(format: String(localized: "arrival.eta %@"), clock(arrival)))
                            .font(Theme.number(22))
                            .foregroundStyle(Theme.text)
                        if let state = estimate.atArrival {
                            Text(atArrivalText(state))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(color(state))
                        }
                    }
                    Text(String(format: String(localized: "arrival.basis %@ %@"),
                                speed(estimate.distanceM / arrival.timeIntervalSince(now)),
                                DistanceText.short(estimate.distanceM)))
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            } else {
                Text("arrival.needsRiding").font(.caption).foregroundStyle(Theme.muted)
            }
            if let required = estimate.requiredMps, case .open(let closesIn?) = estimate.now {
                Text(required > ArrivalMath.reachableMps
                     ? String(format: String(localized: "arrival.outOfReach %@"), duration(closesIn))
                     : String(format: String(localized: "arrival.required %@ %@"), duration(closesIn), speed(required)))
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 4)
    }

    private var nowText: String {
        switch estimate.now {
        case .open(let closesIn?):
            String(format: String(localized: "arrival.openUntil %@ %@"), clock(minutes: closesIn), duration(closesIn))
        case .open(nil): String(localized: "arrival.alwaysOpen")
        case .closed(let opensIn?): String(format: String(localized: "arrival.closedUntil %@"), clock(minutes: opensIn))
        case .closed(nil): String(localized: "arrival.closedWeek")
        case .unknown: String(localized: "arrival.unknownNow")
        }
    }

    private func atArrivalText(_ state: OpenState) -> String {
        switch state {
        case .open: String(localized: "arrival.thenOpen")
        case .closed(let opensIn?):
            String(format: String(localized: "arrival.thenClosedOpens %@"),
                   clock(estimate.arrival!.addingTimeInterval(Double(opensIn) * 60)))
        case .closed(nil): String(localized: "arrival.thenClosed")
        case .unknown: String(localized: "arrival.thenUnknown")
        }
    }

    private func color(_ state: OpenState) -> Color {
        switch state {
        case .open: Theme.open
        case .closed: Theme.closed
        case .unknown: Theme.faint
        }
    }

    /// The time, with the weekday when it is not today.
    private func clock(_ date: Date) -> String {
        Calendar.current.isDate(date, inSameDayAs: now)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }
    private func clock(minutes: Int) -> String { clock(now.addingTimeInterval(Double(minutes) * 60)) }

    private func duration(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes) min" : String(format: "%d:%02d h", minutes / 60, minutes % 60)
    }

    private func speed(_ mps: Double) -> String {
        (mps * 3.6).formatted(.number.precision(.fractionLength(0))) + " km/h"
    }
}

/// A public holiday at the point, set apart so it is not missed: the hours
/// may not be the usual ones.
struct HolidayBanner: View {
    let holiday: Holiday
    let region: String
    let poi: Poi
    let onArrival: Bool

    var body: some View {
        Section {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "calendar.badge.exclamationmark")
                    .font(.title2)
                    .foregroundStyle(Theme.amber)
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(format: String(localized: onArrival ? "holiday.onArrival %@" : "holiday.today %@"),
                                HolidayText.region(region)))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.amber)
                    Text(HolidayText.title(holiday, region: region))
                        .font(.subheadline)
                        .foregroundStyle(Theme.text)
                    Text(HolidayText.hours(poi))
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            .listRowBackground(Theme.amber.opacity(0.16))
        }
    }
}
