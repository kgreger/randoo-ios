/// How the ride map is turned while it follows the rider. Stored in the
/// settings, so the raw values must stay stable.
enum MapOrientation: String, CaseIterable {
    /// The direction of travel points up.
    case headingUp
    /// North points up.
    case northUp

    static let storageKey = "mapOrientation"

    var toggled: MapOrientation {
        self == .headingUp ? .northUp : .headingUp
    }
}
