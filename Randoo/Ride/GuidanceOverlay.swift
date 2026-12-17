import SwiftUI

/// The lean guidance on top of the map: distance left, where to head, and
/// what comes after.
struct GuidanceOverlay: View {
    let ride: RideModel
    let guidance: Guidance
    let state: GuideState
    /// How the map is turned; the arrow points the way on the screen.
    let mapHeading: MapHeading
    /// Sits on the map below the top card, on the right.
    let orientationButton: MapOrientationButton
    var onReturn: () -> Void
    /// Cancel: back to the point's details.
    var onEnd: () -> Void
    /// Back on the route: on with the ride.
    var onDone: () -> Void

    private var poiName: String {
        guidance.poi.name ?? Categories.name(ride.plan.categoryId(for: guidance.poi))
    }

    var body: some View {
        VStack(spacing: 10) {
            topCard
            HStack {
                Spacer()
                orientationButton
            }
            Spacer()
            bottomCard
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        // Leaves the map attribution below the card visible.
        .padding(.bottom, 24)
    }

    private var topCard: some View {
        HStack(spacing: 14) {
            Image(systemName: state.arrived ? "checkmark" : "location.north.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Theme.onCoral)
                .rotationEffect(.degrees(state.arrived ? 0 : arrowAngle))
                .animation(.easeOut(duration: 0.3), value: arrowAngle)
                .frame(width: 56, height: 56)
                .background(Theme.coral, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                if state.arrived {
                    Text(guidance.leg == .toPoi ? "guide.arrived" : "guide.backOnRoute")
                        .font(Theme.number(24))
                } else {
                    Text(DistanceText.short(state.remainingM))
                        .font(Theme.number(34, weight: .bold))
                }
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 20))
        .foregroundStyle(Theme.text)
    }

    private var subtitle: String? {
        if state.arrived { return guidance.leg == .toPoi ? poiName : nil }
        let target = guidance.leg == .toPoi
            ? String(format: String(localized: "guide.to %@"), poiName)
            : String(localized: "guide.toRoute")
        guard let bearing = state.bearing else { return target }
        let compass = Localized.string(GuideMath.compassKey(bearing))
        return "\(target), \(compass)"
    }

    private var arrowAngle: Double {
        guard let bearing = state.bearing else { return 0 }
        return bearing - mapHeading.direction
    }

    private var bottomCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(guidance.leg == .toPoi ? "guide.afterwards" : "guide.returning")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                    Text(guidance.mode == .strict ? "poi.strict" : "poi.flexible")
                        .font(.headline)
                }
                Spacer()
                Button(action: onEnd) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .frame(width: 44, height: 44)
                        .background(Theme.row, in: Circle())
                }
                .accessibilityLabel(Text("guide.end"))
            }
            if state.dashed {
                Text(guidance.leg == .backToRoute && guidance.mode == .flexible
                     ? "guide.flexibleNote" : "guide.straightNote")
                    .font(.caption)
                    .foregroundStyle(Theme.faint)
            }
            if guidance.leg == .toPoi {
                Button(action: onReturn) {
                    Label("guide.backToRoute", systemImage: "arrow.uturn.backward")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.onCoral)
            } else if state.arrived {
                Button(action: onDone) {
                    Text("guide.done")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Theme.onCoral)
            }
        }
        .padding(14)
        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 20))
        .foregroundStyle(Theme.text)
    }
}
