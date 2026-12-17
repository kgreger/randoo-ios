import SwiftUI

/// Round map button that shows the current orientation and switches to the
/// other one: an arrow for direction of travel, "N" for north up.
struct MapOrientationButton: View {
    let orientation: MapOrientation
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                switch orientation {
                case .headingUp:
                    Image(systemName: "location.north.line.fill")
                        .font(.system(size: 18, weight: .semibold))
                case .northUp:
                    Text(verbatim: "N")
                        .font(Theme.title(20, weight: .bold))
                }
            }
            .foregroundStyle(Theme.coral)
            .frame(width: 48, height: 48)
            .background(Theme.sheet, in: Circle())
        }
        .accessibilityLabel(Text(orientation == .headingUp ? "map.orientation.headingUp" : "map.orientation.northUp"))
    }
}
