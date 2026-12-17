import Observation
import SwiftUI

/// Which way the ride map is turned right now, written by the map and read
/// by the compass button. Kept apart so a turning map only redraws the
/// views that read it.
@Observable
final class MapHeading {
    /// Degrees clockwise from north at the top of the screen.
    var direction: Double = 0
    /// The map follows the rider turned with the direction of travel.
    var followingCourse = false

    /// What a tap on the compass button switches to.
    var next: MapOrientation {
        MapOrientation.next(mapDirection: direction, followingCourse: followingCourse)
    }
}

/// Round compass button: the needle shows where north is on the map. A tap
/// turns the map north up, or, when it already is, to the direction of
/// travel.
struct MapOrientationButton: View {
    let heading: MapHeading
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            CompassNeedle()
                .rotationEffect(.degrees(-heading.direction))
                .frame(width: 48, height: 48)
                .background(Theme.sheet, in: Circle())
        }
        .accessibilityLabel(Text(heading.next == .headingUp ? "map.orientation.toHeading" : "map.orientation.toNorth"))
    }
}

/// "N" above a needle, coral to the north and muted to the south.
private struct CompassNeedle: View {
    var body: some View {
        VStack(spacing: 1) {
            Text(verbatim: "N")
                .font(Theme.title(10, weight: .bold))
                .foregroundStyle(Theme.coral)
            ZStack {
                Needle().fill(Theme.coral)
                Needle().fill(Theme.muted).rotationEffect(.degrees(180))
            }
            .frame(width: 9, height: 24)
        }
        // Centres the needle, not the needle plus the letter.
        .offset(y: -6)
    }

    /// The northern half: a narrow triangle from the centre to the tip.
    private struct Needle: Shape {
        func path(in rect: CGRect) -> Path {
            Path { p in
                p.move(to: CGPoint(x: rect.midX, y: rect.minY))
                p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
                p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
                p.closeSubpath()
            }
        }
    }
}
