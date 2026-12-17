import Foundation

/// Which holiday region a point lies in: a German state ("DE-NW"), "NL" or
/// "BE". Offline, from simplified boundaries bundled with the app
/// (regions.json, built from OpenStreetMap admin boundaries with a tolerance
/// of about 50 m), so a point right on a state border may land on either side.
struct RegionMap {
    struct Region {
        let id: String
        /// Rings as flat [lat, lon, lat, lon, …]; outer and inner rings
        /// together, read with the even-odd rule.
        let rings: [[Double]]
        let minLat, maxLat, minLon, maxLon: Double

        init(id: String, rings: [[Double]]) {
            self.id = id
            self.rings = rings
            var minLat = Double.infinity, maxLat = -Double.infinity
            var minLon = Double.infinity, maxLon = -Double.infinity
            for ring in rings {
                for i in stride(from: 0, to: ring.count - 1, by: 2) {
                    minLat = min(minLat, ring[i]); maxLat = max(maxLat, ring[i])
                    minLon = min(minLon, ring[i + 1]); maxLon = max(maxLon, ring[i + 1])
                }
            }
            (self.minLat, self.maxLat, self.minLon, self.maxLon) = (minLat, maxLat, minLon, maxLon)
        }

        func contains(_ p: LatLon) -> Bool {
            guard p.lat >= minLat, p.lat <= maxLat, p.lon >= minLon, p.lon <= maxLon else { return false }
            var inside = false
            for ring in rings {
                var j = ring.count - 2
                for i in stride(from: 0, to: ring.count - 1, by: 2) {
                    let (yi, xi, yj, xj) = (ring[i], ring[i + 1], ring[j], ring[j + 1])
                    if (yi > p.lat) != (yj > p.lat), p.lon < (xj - xi) * (p.lat - yi) / (yj - yi) + xi {
                        inside.toggle()
                    }
                    j = i
                }
            }
            return inside
        }
    }

    let regions: [Region]

    func region(at point: LatLon) -> String? {
        regions.first { $0.contains(point) }?.id
    }

    static let shared: RegionMap = {
        struct File: Decodable {
            struct Entry: Decodable {
                let id: String
                let rings: [[Double]]
            }
            let regions: [Entry]
        }
        guard let url = Bundle.main.url(forResource: "regions", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else { return RegionMap(regions: []) }
        return RegionMap(regions: file.regions.map { Region(id: $0.id, rings: $0.rings) })
    }()
}
