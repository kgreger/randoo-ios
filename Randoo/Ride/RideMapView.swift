import MapLibre
import SwiftUI

/// What the ride map asks the camera to do next.
enum MapCommand: Equatable {
    case none
    case fitRoute
    /// Follow the rider, turned the way the orientation setting says.
    case follow
    /// The compass button: follow in that orientation, or only turn the
    /// map north when it is not following.
    case orient(MapOrientation)
    case showPoi(String)
}

/// MapLibre map with the route, the paths to the points and the points.
/// Coordinates are stored [lat, lon] and only become CLLocationCoordinate2D
/// (and GeoJSON [lon, lat] inside MapLibre) here.
struct RideMapView: UIViewRepresentable {
    let ride: RideModel
    var selectedPoiId: String?
    /// The line the guidance draws, nil when none is running.
    var guide: GuideState?
    var orientation: MapOrientation
    /// How much of the map the list covers.
    var list: CameraFrame.ListHeight
    /// Written whenever the map turns or changes how it follows.
    let heading: MapHeading
    @Binding var command: MapCommand
    var onSelectPoi: (String?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MLNMapView {
        let map = MLNMapView(frame: .zero, styleURL: AppConfig.mapStyleURL)
        map.delegate = context.coordinator
        map.backgroundColor = UIColor(Theme.background)
        map.showsUserLocation = true
        map.tintColor = UIColor(Theme.coral)
        // The orientation button shows the mode and turns the map north.
        map.compassView.compassVisibility = .hidden
        map.attributionButton.isHidden = true
        map.logoView.isHidden = true
        map.allowsRotating = true
        map.addGestureRecognizer(UITapGestureRecognizer(
            target: context.coordinator, action: #selector(Coordinator.tapped(_:))))
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.applySelection(on: map)
        context.coordinator.applyGuide(on: map)
        // A map the rider has moved stays where it is.
        if guide != nil || map.userTrackingMode != .none { context.coordinator.applyFollowInsets(on: map) }
        if command != .none {
            let next = command
            DispatchQueue.main.async { command = .none }
            context.coordinator.perform(next, on: map)
        }
    }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var parent: RideMapView
        private var styleReady = false
        private var appliedSelection: String?
        private var didInitialFit = false
        private var appliedGuide: GuideState?
        /// Retries left while the map turns north after leaving
        /// followWithCourse; a location update can stop the turn halfway.
        private var northRetries = 0
        /// Waits for the map style to be reachable again.
        private var styleRetry: Task<Void, Never>?
        private static let styleRetrySeconds = 30

        init(_ parent: RideMapView) { self.parent = parent }

        deinit { styleRetry?.cancel() }

        /// Without a network and a cached style nothing would be drawn at all.
        /// An empty bundled style still carries the route and the points.
        func mapViewDidFailLoadingMap(_ map: MLNMapView, withError error: Error) {
            guard !styleReady, styleRetry == nil,
                  let offline = Bundle.main.url(forResource: "offline-style", withExtension: "json") else { return }
            map.styleURL = offline
            styleRetry = Task { @MainActor [weak self, weak map] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(Self.styleRetrySeconds))
                    // Checked first, so the route never disappears for an
                    // attempt that fails.
                    guard !Task.isCancelled, await Self.isReachable(AppConfig.mapStyleURL) else { continue }
                    guard let self, let map else { return }
                    self.styleRetry = nil
                    self.styleReady = false
                    map.styleURL = AppConfig.mapStyleURL
                    return
                }
            }
        }

        private static func isReachable(_ url: URL) async -> Bool {
            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            guard let (_, response) = try? await URLSession.shared.data(for: request) else { return false }
            return (response as? HTTPURLResponse)?.statusCode == 200
        }

        func mapView(_ map: MLNMapView, didFinishLoading style: MLNStyle) {
            styleReady = true
            addLayers(to: style)
            appliedSelection = nil
            applySelection(on: map)
            appliedGuide = nil
            applyGuide(on: map)
            if !didInitialFit {
                didInitialFit = true
                perform(.fitRoute, on: map)
            }
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let map = gesture.view as? MLNMapView else { return }
            let point = gesture.location(in: map)
            let box = CGRect(x: point.x - 22, y: point.y - 22, width: 44, height: 44)
            let hit = map.visibleFeatures(in: box, styleLayerIdentifiers: ["poi-icons"])
                .compactMap { $0.attribute(forKey: "id") as? String }
                .first
            if let hit { parent.onSelectPoi(hit) }
        }

        func perform(_ command: MapCommand, on map: MLNMapView) {
            switch command {
            case .none:
                break
            case .fitRoute:
                fit(parent.ride.route.segments.flatMap { $0 }, on: map)
            case .follow:
                follow(parent.orientation, on: map)
            case .orient(let orientation):
                if orientation == .northUp && map.userTrackingMode == .none {
                    // Not following: only turn, don't jump to the rider.
                    map.resetNorth()
                } else {
                    follow(orientation, on: map)
                }
            case .showPoi(let id):
                guard let poi = parent.ride.pois.first(where: { $0.id == id }) else { return }
                var user: LatLon?
                if let c = map.userLocation?.location?.coordinate, CLLocationCoordinate2DIsValid(c),
                   c.latitude != 0 || c.longitude != 0 {
                    user = LatLon(lat: c.latitude, lon: c.longitude)
                }
                fit(CameraFrame.points(for: poi, user: user), on: map, minSpanM: CameraFrame.poiMinSpanM)
            }
        }

        /// Keeps the rider in the free space between the guidance cards, or
        /// between the plan capsule and the list.
        func applyFollowInsets(on map: MLNMapView) {
            guard map.bounds.height > 0 else { return }
            guard parent.guide == nil else {
                return setInsets(UIEdgeInsets(top: 140, left: 0, bottom: 230, right: 0), on: map)
            }
            let safe = map.window?.safeAreaInsets ?? .zero
            let free = CameraFrame.followInsets(list: parent.list, mapHeight: map.bounds.height,
                                                safeTop: safe.top, safeBottom: safe.bottom)
            setInsets(UIEdgeInsets(top: free.top, left: 0, bottom: free.bottom, right: 0), on: map)
        }

        private func setInsets(_ insets: UIEdgeInsets, on map: MLNMapView) {
            guard map.contentInset != insets else { return }
            map.setContentInset(insets, animated: true, completionHandler: nil)
        }

        private func follow(_ orientation: MapOrientation, on map: MLNMapView) {
            applyFollowInsets(on: map)
            switch orientation {
            case .headingUp:
                map.setUserTrackingMode(.followWithCourse, animated: true, completionHandler: nil)
            case .northUp:
                map.setUserTrackingMode(.follow, animated: true, completionHandler: nil)
                // Leaving followWithCourse keeps the last rotation.
                if map.direction != 0 {
                    northRetries = 5
                    map.setDirection(0, animated: true)
                }
            }
        }

        func mapViewRegionIsChanging(_ map: MLNMapView) {
            report(direction: map.direction)
        }

        func mapView(_ map: MLNMapView, regionDidChangeAnimated animated: Bool) {
            report(direction: map.direction)
            guard northRetries > 0 else { return }
            guard map.userTrackingMode == .follow, map.direction != 0 else {
                northRetries = 0
                return
            }
            northRetries -= 1
            // Not from inside the callback: turning here calls it again.
            DispatchQueue.main.async { map.setDirection(0, animated: true) }
        }

        func mapView(_ map: MLNMapView, didChange mode: MLNUserTrackingMode, animated: Bool) {
            let heading = parent.heading
            DispatchQueue.main.async { heading.followingCourse = mode == .followWithCourse }
        }

        /// Async, since the camera can also move during a SwiftUI update.
        private func report(direction: Double) {
            let heading = parent.heading
            guard heading.direction != direction else { return }
            DispatchQueue.main.async { heading.direction = direction }
        }

        /// Frames the points in the space the top bar and the sheet leave
        /// free. A minimum span keeps a short path from zooming in too far.
        private func fit(_ points: [LatLon], on map: MLNMapView, minSpanM: Double = 0) {
            guard let box = CameraFrame.bounds(points, minSpanM: minSpanM) else { return }
            map.userTrackingMode = .none
            // The edge padding below already leaves the covered parts free.
            setInsets(.zero, on: map)
            let list = parent.list.points(mapHeight: map.bounds.height, safeBottom: map.window?.safeAreaInsets.bottom ?? 0)
            let bottom = max(160, map.bounds.height * 0.45, list + 40)
            let padding = UIEdgeInsets(top: 120, left: 40, bottom: bottom, right: 40)
            // Overviews are north up, whatever the orientation while riding.
            let northUp = map.camera
            northUp.heading = 0
            let camera = map.camera(
                northUp, fitting: MLNCoordinateBounds(sw: box.sw.coordinate, ne: box.ne.coordinate),
                edgePadding: padding)
            // The fitted camera only has the right zoom. The padding here moves
            // its centre into the free part.
            map.setCamera(camera, withDuration: 0.3, animationTimingFunction: CAMediaTimingFunction(name: .easeInEaseOut),
                          edgePadding: padding, completionHandler: nil)
        }

        func applySelection(on map: MLNMapView) {
            guard styleReady, let style = map.style, appliedSelection != parent.selectedPoiId else { return }
            appliedSelection = parent.selectedPoiId
            let id = parent.selectedPoiId ?? ""
            let predicate = NSPredicate(format: "id == %@", id)
            (style.layer(withIdentifier: "connector-selected") as? MLNLineStyleLayer)?.predicate = predicate
            (style.layer(withIdentifier: "poi-selected") as? MLNCircleStyleLayer)?.predicate = predicate
        }

        /// Redraws the guidance line and target when they change.
        func applyGuide(on map: MLNMapView) {
            guard styleReady, let style = map.style, appliedGuide != parent.guide else { return }
            appliedGuide = parent.guide
            guard let source = style.source(withIdentifier: "guide") as? MLNShapeSource else { return }
            guard let guide = parent.guide, guide.line.count >= 2 else {
                source.shape = MLNShapeCollectionFeature(shapes: [])
                return
            }
            let line = polyline(guide.line.map(\.coordinate))
            line.attributes = ["dashed": guide.dashed]
            let target = MLNPointFeature()
            target.coordinate = guide.target.coordinate
            target.attributes = ["target": true]
            source.shape = MLNShapeCollectionFeature(shapes: [line, target])
        }

        // MARK: Layers

        private func addLayers(to style: MLNStyle) {
            let ride = parent.ride
            let coral = UIColor(Theme.coral), amber = UIColor(Theme.amber)

            // Route: halo underneath, coral on top.
            let routeLines = ride.route.segments.map { polyline($0.map(\.coordinate)) }
            let routeSource = MLNShapeSource(identifier: "route", shape: MLNShapeCollectionFeature(shapes: routeLines))
            style.addSource(routeSource)
            let halo = MLNLineStyleLayer(identifier: "route-halo", source: routeSource)
            halo.lineColor = NSExpression(forConstantValue: UIColor(hex: Theme.coralHaloHex).withAlphaComponent(0.45))
            halo.lineWidth = NSExpression(forConstantValue: 9)
            round(halo)
            style.addLayer(halo)
            let line = MLNLineStyleLayer(identifier: "route-line", source: routeSource)
            line.lineColor = NSExpression(forConstantValue: coral)
            line.lineWidth = NSExpression(forConstantValue: 4.5)
            round(line)
            style.addLayer(line)

            // Paths to the points: solid when routed, dashed when straight.
            let connectors: [MLNPolylineFeature] = ride.pois.compactMap { poi in
                let feature = polyline(poi.pathToPoi.map(\.coordinate))
                feature.attributes = ["id": poi.id, "routed": poi.is_routed]
                return feature
            }
            let connectorSource = MLNShapeSource(
                identifier: "connectors", shape: MLNShapeCollectionFeature(shapes: connectors))
            style.addSource(connectorSource)
            let routed = MLNLineStyleLayer(identifier: "connector-routed", source: connectorSource)
            routed.predicate = NSPredicate(format: "routed == YES")
            routed.lineColor = NSExpression(forConstantValue: amber)
            routed.lineWidth = NSExpression(forConstantValue: 2.5)
            routed.lineOpacity = NSExpression(forConstantValue: 0.8)
            round(routed)
            style.addLayer(routed)
            let straight = MLNLineStyleLayer(identifier: "connector-straight", source: connectorSource)
            straight.predicate = NSPredicate(format: "routed == NO")
            straight.lineColor = NSExpression(forConstantValue: amber)
            straight.lineWidth = NSExpression(forConstantValue: 2.5)
            straight.lineOpacity = NSExpression(forConstantValue: 0.8)
            straight.lineDashPattern = NSExpression(forConstantValue: [2, 2])
            style.addLayer(straight)
            let selected = MLNLineStyleLayer(identifier: "connector-selected", source: connectorSource)
            selected.predicate = NSPredicate(format: "id == ''")
            selected.lineColor = NSExpression(forConstantValue: amber)
            selected.lineWidth = NSExpression(forConstantValue: 6)
            round(selected)
            style.addLayer(selected)

            // Guidance: the line still to ride and its end, above the paths.
            let guideSource = MLNShapeSource(identifier: "guide", shape: MLNShapeCollectionFeature(shapes: []))
            style.addSource(guideSource)
            let guideCasing = MLNLineStyleLayer(identifier: "guide-casing", source: guideSource)
            guideCasing.lineColor = NSExpression(forConstantValue: UIColor(Theme.onCoral))
            guideCasing.lineWidth = NSExpression(forConstantValue: 10)
            round(guideCasing)
            style.addLayer(guideCasing)
            let guideSolid = MLNLineStyleLayer(identifier: "guide-solid", source: guideSource)
            guideSolid.predicate = NSPredicate(format: "dashed == NO")
            guideSolid.lineColor = NSExpression(forConstantValue: amber)
            guideSolid.lineWidth = NSExpression(forConstantValue: 6)
            round(guideSolid)
            style.addLayer(guideSolid)
            let guideDashed = MLNLineStyleLayer(identifier: "guide-dashed", source: guideSource)
            guideDashed.predicate = NSPredicate(format: "dashed == YES")
            guideDashed.lineColor = NSExpression(forConstantValue: amber)
            guideDashed.lineWidth = NSExpression(forConstantValue: 6)
            guideDashed.lineDashPattern = NSExpression(forConstantValue: [1.5, 1.5])
            style.addLayer(guideDashed)
            let guideTarget = MLNCircleStyleLayer(identifier: "guide-target", source: guideSource)
            guideTarget.predicate = NSPredicate(format: "target == YES")
            guideTarget.circleRadius = NSExpression(forConstantValue: 9)
            guideTarget.circleColor = NSExpression(forConstantValue: coral)
            guideTarget.circleStrokeColor = NSExpression(forConstantValue: UIColor(Theme.text))
            guideTarget.circleStrokeWidth = NSExpression(forConstantValue: 3)
            style.addLayer(guideTarget)

            // Points: a highlight ring for the selected one, then icons.
            for id in Set(ride.pois.map { ride.plan.categoryId(for: $0) }) {
                style.setImage(Self.markerImage(symbol: Categories.symbol(id)), forName: "cat-\(id)")
            }
            let points: [MLNPointFeature] = ride.pois.map { poi in
                let feature = MLNPointFeature()
                feature.coordinate = poi.position.coordinate
                feature.attributes = ["id": poi.id, "icon": "cat-\(ride.plan.categoryId(for: poi))"]
                return feature
            }
            let poiSource = MLNShapeSource(identifier: "pois", shape: MLNShapeCollectionFeature(shapes: points))
            style.addSource(poiSource)
            let ring = MLNCircleStyleLayer(identifier: "poi-selected", source: poiSource)
            ring.predicate = NSPredicate(format: "id == ''")
            ring.circleRadius = NSExpression(forConstantValue: 24)
            ring.circleColor = NSExpression(forConstantValue: amber.withAlphaComponent(0.35))
            ring.circleStrokeColor = NSExpression(forConstantValue: amber)
            ring.circleStrokeWidth = NSExpression(forConstantValue: 2)
            style.addLayer(ring)
            let icons = MLNSymbolStyleLayer(identifier: "poi-icons", source: poiSource)
            icons.iconImageName = NSExpression(forKeyPath: "icon")
            icons.iconAllowsOverlap = NSExpression(forConstantValue: true)
            icons.iconIgnoresPlacement = NSExpression(forConstantValue: true)
            style.addLayer(icons)
        }

        private func polyline(_ coords: [CLLocationCoordinate2D]) -> MLNPolylineFeature {
            var c = coords
            return MLNPolylineFeature(coordinates: &c, count: UInt(c.count))
        }

        private func round(_ layer: MLNLineStyleLayer) {
            layer.lineCap = NSExpression(forConstantValue: "round")
            layer.lineJoin = NSExpression(forConstantValue: "round")
        }

        /// A dark disc with an amber ring and the category's SF Symbol.
        static func markerImage(symbol: String) -> UIImage {
            let size = CGSize(width: 32, height: 32)
            return UIGraphicsImageRenderer(size: size).image { _ in
                let rect = CGRect(origin: .zero, size: size).insetBy(dx: 1.5, dy: 1.5)
                let disc = UIBezierPath(ovalIn: rect)
                UIColor(Theme.onCoral).setFill(); disc.fill()
                UIColor(Theme.amber).setStroke(); disc.lineWidth = 2; disc.stroke()
                let config = UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
                if let icon = UIImage(systemName: symbol, withConfiguration: config)?
                    .withTintColor(UIColor(Theme.text), renderingMode: .alwaysOriginal) {
                    let s = icon.size
                    icon.draw(in: CGRect(x: (size.width - s.width) / 2, y: (size.height - s.height) / 2,
                                         width: s.width, height: s.height))
                }
            }
        }
    }
}

extension UIColor {
    convenience init(hex: String) {
        let value = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        self.init(red: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
                  blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }
}
