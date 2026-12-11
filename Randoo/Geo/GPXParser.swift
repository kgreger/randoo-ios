import Foundation

/// A waypoint the file itself carries, such as a brevet control.
struct RouteWaypoint: Hashable {
    let name: String?
    let position: LatLon
}

struct ParsedGPX {
    /// One line per recorded segment. A break is a real gap and is never
    /// bridged, but route-km keep counting across it.
    var segments: [[LatLon]] = []
    var waypoints: [RouteWaypoint] = []
}

/// Reads tracks (each <trkseg>), routes (<rte>) and top-level waypoints,
/// skipping the waypoints Randoo wrote itself (<src>Randoo</src>).
final class GPXParser: NSObject, XMLParserDelegate {
    private var result = ParsedGPX()
    private var current: [LatLon] = []
    private var depth: [String] = []
    private var wpt: (pos: LatLon, name: String?, src: String?)?
    private var text = ""

    static func parse(_ gpx: String) -> ParsedGPX {
        let delegate = GPXParser()
        let parser = XMLParser(data: Data(gpx.utf8))
        parser.delegate = delegate
        parser.parse()
        return delegate.result
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        let local = name.components(separatedBy: ":").last ?? name
        let parent = depth.last
        depth.append(local)
        text = ""
        switch local {
        case "trkseg", "rte":
            current = []
        case "trkpt", "rtept":
            if let p = point(attributes) { current.append(p) }
        case "wpt" where parent == "gpx":
            if let p = point(attributes) { wpt = (p, nil, nil) }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let local = depth.popLast() ?? name
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch local {
        case "trkseg", "rte":
            if current.count > 1 { result.segments.append(current) }
            current = []
        case "name" where depth.last == "wpt":
            wpt?.name = value.isEmpty ? nil : value
        case "src" where depth.last == "wpt":
            wpt?.src = value
        case "wpt":
            if let w = wpt, w.src != "Randoo" {
                result.waypoints.append(RouteWaypoint(name: w.name, position: w.pos))
            }
            wpt = nil
        default:
            break
        }
        text = ""
    }

    private func point(_ attributes: [String: String]) -> LatLon? {
        guard let lat = attributes["lat"].flatMap(Double.init),
              let lon = attributes["lon"].flatMap(Double.init) else { return nil }
        return LatLon(lat: lat, lon: lon)
    }
}
