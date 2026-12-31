import SwiftUI

struct PlansView: View {
    @Environment(AuthService.self) private var auth
    @Environment(PlanStore.self) private var store
    var onRide: () -> Void

    var body: some View {
        NavigationStack {
            List {
                SignInAgainSection()
                if let error = store.listError, !auth.needsSignIn {
                    Section {
                        Label(error, systemImage: "wifi.exclamationmark")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                }
                if store.summaries.isEmpty && !store.isRefreshing {
                    Section { Text("plans.empty").foregroundStyle(Theme.muted) }
                }
                if let active = store.summaries.first(where: { $0.id == store.activePlanId }) {
                    Section("plans.riding") { row(active) }
                }
                Section {
                    ForEach(store.summaries.filter { $0.id != store.activePlanId }) { row($0) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("plans.title")
            .navigationDestination(for: PlanSummary.self) { PlanDetailView(summary: $0, onRide: onRide) }
            .refreshable { await store.refreshList() }
            .overlay {
                if store.isRefreshing && store.summaries.isEmpty { ProgressView() }
            }
            .task { await store.refreshList() }
        }
    }

    private func row(_ plan: PlanSummary) -> some View {
        NavigationLink(value: plan) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(plan.name).font(Theme.title(18)).lineLimit(2)
                    Spacer()
                    if plan.id == store.activePlanId {
                        Text("plans.ridingBadge")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Theme.coral, in: Capsule())
                            .foregroundStyle(Theme.onCoral)
                    }
                }
                HStack(spacing: 12) {
                    if let distance = plan.routes?.distance_m {
                        Text("\(DistanceText.km(distance)) km")
                    }
                    Text("plans.points \(plan.poi_count)")
                    if store.cachedIds.contains(plan.id) {
                        Label("plans.offlineReady", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Theme.amber)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Theme.row)
    }
}

struct PlanDetailView: View {
    @Environment(PlanStore.self) private var store
    let summary: PlanSummary
    var onRide: () -> Void

    @State private var plan: Plan?
    #if DEBUG
    @State private var check: DataCheck?
    #endif
    @State private var error: String?

    var body: some View {
        List {
            Section {
                LabeledContent("plans.route", value: summary.routes?.name ?? "–")
                if let distance = summary.routes?.distance_m {
                    LabeledContent("plans.length", value: "\(DistanceText.km(distance)) km")
                }
                LabeledContent("plans.pointCount", value: "\(summary.poi_count)")
                LabeledContent("plans.radius", value: "\(summary.radius_m) m")
            }
            .listRowBackground(Theme.row)

            Section {
                if store.downloading.contains(summary.id) {
                    HStack { ProgressView(); Text("plans.downloading") }
                } else if store.cachedIds.contains(summary.id) {
                    Label("plans.offlineReady", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.amber)
                    Button("plans.update") { load(force: true) }
                } else {
                    Button("plans.download") { load(force: true) }
                }
                if let error { Text(error).font(.footnote).foregroundStyle(Theme.coral) }
            }
            .listRowBackground(Theme.row)

            #if DEBUG
            if let check {
                Section("plans.dataCheck") {
                    LabeledContent("plans.check.segments", value: "\(check.segments)")
                    LabeledContent("plans.check.trackLength", value: "\(DistanceText.km(check.trackLengthM)) km")
                    LabeledContent("plans.check.visible", value: "\(check.visiblePois) / \(check.totalPois)")
                    LabeledContent("plans.check.routed", value: "\(check.routed)")
                    LabeledContent("plans.check.order", value: check.orderVerdict)
                }
                .font(.footnote)
                .listRowBackground(Theme.row)
            }
            #endif

            Section {
                Button {
                    store.startRide(summary.id)
                    onRide()
                } label: {
                    Text(summary.id == store.activePlanId ? "plans.continueRide" : "plans.startRide")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .listRowBackground(Theme.coral)
                .foregroundStyle(Theme.onCoral)
                .disabled(plan == nil)
            }

            if summary.id == store.activePlanId {
                Section {
                    Button("ride.endPlan", role: .destructive) { store.endRide() }
                        .frame(maxWidth: .infinity, minHeight: 44)
                } footer: {
                    Text("ride.endNote")
                }
                .listRowBackground(Theme.row)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(summary.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { load(force: false) }
    }

    private func load(force: Bool) {
        Task {
            do {
                let loaded = try await store.plan(id: summary.id, forceDownload: force)
                plan = loaded
                #if DEBUG
                check = DataCheck(plan: loaded)
                #endif
                error = nil
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

#if DEBUG
/// A quick look at a downloaded plan: does the GPX parse, and which way round
/// are meeting_point and connector_path stored.
struct DataCheck {
    let segments: Int
    let trackLengthM: Double
    let totalPois: Int
    let visiblePois: Int
    let routed: Int
    let orderVerdict: String

    init(plan: Plan) {
        let gpx = GPXParser.parse(plan.routes?.gpx ?? "")
        let geometry = RouteGeometry(segments: gpx.segments)
        segments = gpx.segments.count
        trackLengthM = geometry.lengthM
        totalPois = plan.pois.count
        visiblePois = plan.visiblePois.count
        routed = plan.pois.filter(\.is_routed).count

        // Read as [lat, lon], a meeting point lies on the route and the last
        // connector point is the POI itself. Swapped, both are far off.
        var asStored: [Double] = [], swapped: [Double] = []
        for poi in plan.pois.prefix(50) {
            let m = poi.meeting_point
            if let p = geometry.position(of: m) { asStored.append(p.offM) }
            if let p = geometry.position(of: LatLon(lat: m.lon, lon: m.lat)) { swapped.append(p.offM) }
        }
        // Routed paths stop at the path network, so allow a little gap.
        let endsAtPoi = plan.pois.prefix(50).filter {
            guard let last = $0.connector_path.last else { return false }
            return Geo.haversineM(last, $0.position) < 60
        }.count
        let median = { (v: [Double]) in v.sorted()[safe: v.count / 2] ?? .nan }
        let stored = median(asStored), flipped = median(swapped)
        orderVerdict = stored < flipped
            ? "[lat, lon] ✓ (\(Int(stored)) m, \(endsAtPoi)/\(min(50, plan.pois.count)))"
            : "[lon, lat]? (\(Int(stored)) m vs \(Int(flipped)) m)"
    }
}
#endif

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
