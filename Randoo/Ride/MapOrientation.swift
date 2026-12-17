/// How the ride map is turned while it follows the rider. Stored in the
/// settings, so the raw values must stay stable.
enum MapOrientation: String, CaseIterable {
    /// The direction of travel points up.
    case headingUp
    /// North points up.
    case northUp

    static let storageKey = "mapOrientation"

    /// Up to this many degrees off north still counts as north up.
    static let northToleranceDeg = 0.5

    static func isNorthUp(_ mapDirection: Double) -> Bool {
        let d = mapDirection.truncatingRemainder(dividingBy: 360)
        return abs(d) <= northToleranceDeg || abs(d) >= 360 - northToleranceDeg
    }

    /// What a tap on the compass button switches to. Only a map that shows
    /// north up turns to the direction of travel; a map in the direction of
    /// travel or turned by hand goes north up.
    static func next(mapDirection: Double, followingCourse: Bool) -> MapOrientation {
        !followingCourse && isNorthUp(mapDirection) ? .headingUp : .northUp
    }
}
