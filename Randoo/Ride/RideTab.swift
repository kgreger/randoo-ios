import SwiftUI

/// The "Unterwegs" tab: the plan the rider is on, or a hint to pick one.
struct RideTab: View {
    @Environment(PlanStore.self) private var store
    var isActive: Bool
    var onShowPlans: () -> Void

    @State private var ride: RideModel?
    @State private var loadedToken: UUID?

    var body: some View {
        Group {
            if let ride {
                RideView(ride: ride, isActive: isActive, onShowPlans: onShowPlans, onEnd: {
                    store.endRide()
                    onShowPlans()
                })
                .id(ObjectIdentifier(ride))
            } else {
                ContentUnavailableView {
                    Label("ride.nonePicked", systemImage: "bicycle")
                } description: {
                    Text("ride.nonePickedHint")
                } actions: {
                    Button("tabs.plans", action: onShowPlans).buttonStyle(.borderedProminent)
                }
                .background(Theme.background)
            }
        }
        .task(id: store.rideToken) {
            // Runs again whenever the tab appears; the same ride carries on.
            guard ride == nil || loadedToken != store.rideToken else { return }
            loadedToken = store.rideToken
            ride = store.activePlanId.flatMap { store.cachedPlan(id: $0) }.map(RideModel.init)
        }
    }
}

struct RideView: View {
    let ride: RideModel
    var isActive: Bool
    var onShowPlans: () -> Void
    var onEnd: () -> Void

    @State private var confirmsEnd = false
    @State private var location = LocationService()
    @State private var command: MapCommand = .none
    @State private var path: [Poi] = []
    @State private var aheadOnly = true
    private static let lowDetent = PresentationDetent.height(CameraFrame.ListHeight.lowPoints)
    private static let thirdDetent = PresentationDetent.fraction(CameraFrame.ListHeight.thirdShare)
    private static let halfDetent = PresentationDetent.fraction(CameraFrame.ListHeight.halfShare)
    @State private var detent: PresentationDetent = Self.thirdDetent
    @AppStorage(MapOrientation.storageKey) private var orientation: MapOrientation = .headingUp
    @State private var mapHeading = MapHeading()

    var body: some View {
        let guide = ride.guide
        ZStack(alignment: .top) {
            RideMapView(ride: ride, selectedPoiId: ride.selectedPoiId, guide: guide, orientation: orientation,
                        list: listHeight, heading: mapHeading, command: $command) { id in
                guard ride.guidance == nil else { return }
                select(id.flatMap { id in ride.pois.first { $0.id == id } })
            }
            .ignoresSafeArea()

            if let guidance = ride.guidance, let guide {
                GuidanceOverlay(ride: ride, guidance: guidance, state: guide,
                                mapHeading: mapHeading,
                                orientationButton: orientationButton,
                                onReturn: {
                                    ride.startReturn()
                                    command = .follow
                                },
                                onEnd: endGuidance,
                                onDone: finishGuidance)
            } else {
                HStack(alignment: .top) {
                    planCapsule
                    Spacer()
                    VStack(spacing: 10) {
                        mapButton("location.fill") { command = .follow }
                        mapButton("point.topleft.down.to.point.bottomright.curvepath") { command = .fitRoute }
                        orientationButton
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 6)
            }

            GeometryReader { geo in
                Text("map.attribution")
                    .font(.system(size: 9))
                    .foregroundStyle(Theme.text.opacity(0.75))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Theme.background.opacity(0.6), in: Capsule())
                    .padding(.leading, 8)
                    .padding(.bottom, 4 + (ride.guidance == nil ? coveredByList(geo) : 0))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        }
        .background(Theme.background)
        .sheet(isPresented: .constant(isActive && ride.guidance == nil)) { sheet }
        .onAppear { location.start() }
        .onDisappear { location.stop() }
        .onChange(of: location.location) { _, new in
            if let new { ride.update(location: new) }
        }
    }

    /// The full list hides the map, so the half one is the most that counts.
    private var listHeight: CameraFrame.ListHeight {
        switch detent {
        case Self.lowDetent: .low
        case Self.thirdDetent: .third
        default: .half
        }
    }

    /// How far the list reaches above the tab bar. The map data licence asks
    /// for a visible credit, so that must stay clear of the list.
    private func coveredByList(_ geo: GeometryProxy) -> CGFloat {
        let safe = geo.safeAreaInsets
        let windows = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }
        let list = listHeight.points(mapHeight: geo.size.height + safe.top + safe.bottom,
                                     safeBottom: windows.first?.safeAreaInsets.bottom ?? 0)
        return max(0, list - safe.bottom)
    }

    private var sheet: some View {
        NavigationStack(path: $path) {
            NextPoisList(ride: ride, aheadOnly: $aheadOnly) { select($0) }
                .navigationTitle("ride.nextPois")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("ride.end") { confirmsEnd = true }
                    }
                }
                // Asks first: a wet glove hits the button easily.
                .alert("ride.endConfirm", isPresented: $confirmsEnd) {
                    Button("ride.endPlan", role: .destructive, action: onEnd)
                    Button("common.cancel", role: .cancel) {}
                } message: {
                    Text("ride.endNote")
                }
                .navigationDestination(for: Poi.self) { poi in
                    PoiDetailView(ride: ride, poi: poi) { mode in
                        ride.startGuidance(to: poi, mode: mode)
                        command = .follow
                    }
                }
        }
        .onChange(of: path) { _, new in
            if new.isEmpty { ride.selectedPoiId = nil }
        }
        .presentationDetents([Self.lowDetent, Self.thirdDetent, Self.halfDetent, .large], selection: $detent)
        .presentationBackgroundInteraction(.enabled(upThrough: Self.halfDetent))
        .presentationBackground(Theme.sheet)
        .presentationCornerRadius(22)
        .interactiveDismissDisabled()
    }

    private var planCapsule: some View {
        Button(action: onShowPlans) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.left").font(.caption.weight(.bold))
                VStack(alignment: .leading, spacing: 1) {
                    Text(ride.plan.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Group {
                        if let p = ride.position {
                            Text("km \(DistanceText.km(p.alongM)) · \(String(localized: "ride.offRoute \(DistanceText.short(p.offM))"))")
                        } else if location.isDenied {
                            Text("ride.locationDenied")
                        } else {
                            Text("ride.waitingForFix")
                        }
                    }
                    .font(Theme.number(13, weight: .medium))
                    .foregroundStyle(Theme.muted)
                }
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .background(Theme.sheet, in: Capsule())
        }
    }

    private func mapButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.coral)
                .frame(width: 48, height: 48)
                .background(Theme.sheet, in: Circle())
        }
    }

    private var orientationButton: MapOrientationButton {
        MapOrientationButton(heading: mapHeading) {
            orientation = mapHeading.next
            command = .orient(orientation)
        }
    }

    private func endGuidance() {
        let poi = ride.guidance?.poi
        ride.endGuidance()
        if let poi { select(poi) } else { command = .follow }
    }

    /// Back on the route: the list of what comes next, following the rider.
    private func finishGuidance() {
        ride.endGuidance()
        ride.selectedPoiId = nil
        path = []
        detent = Self.thirdDetent
        command = .follow
    }

    private func select(_ poi: Poi?) {
        guard let poi else { return }
        ride.selectedPoiId = poi.id
        path = [poi]
        if detent == Self.lowDetent { detent = Self.thirdDetent }
        command = .showPoi(poi.id)
    }
}
