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
                if let today = HoursText.today(item.poi) {
                    Text(today).font(.caption).foregroundStyle(Theme.faint).lineLimit(1)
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
                                    Text(Localized.string(key))
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(Theme.amber.opacity(0.18), in: Capsule())
                                        .foregroundStyle(Theme.amber)
                                }
                            }
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 4, trailing: 16))
            }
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

            Section("hours.title") {
                HoursChartView(poi: poi)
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

    private func metric(_ title: LocalizedStringKey, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(Theme.number(19)).foregroundStyle(Theme.text)
                .minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
