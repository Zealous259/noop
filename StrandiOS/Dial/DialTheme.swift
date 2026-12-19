#if os(iOS)
import SwiftUI
import UIKit
import StrandDesign

// MARK: - Dial design tokens
//
// One colour world per tab. The top half of each tab is the world's colour with the score standing in it
// as an object; everything below sits on light cards. These are the only place the dial screens get a
// colour from, the way `StrandPalette` is for the rest of the app.

enum DialWorld: Equatable {
    case charge, rest, effort, body, strap

    /// Light falls from the top left, the same side the dial is lit from.
    private var hexes: (hi: String, mid: String, lo: String) {
        switch self {
        case .charge: return ("#19985F", "#107E4D", "#0E6F44")
        case .rest:   return ("#5A50CE", "#4942AA", "#3F3992")
        case .effort: return ("#DE5F16", "#BC4F10", "#A9460C")
        case .body:   return ("#C93A62", "#A82C50", "#932544")
        case .strap:  return ("#4D525B", "#363A41", "#292C31")
        }
    }

    var stage: LinearGradient {
        LinearGradient(colors: [Color(hex: hexes.hi), Color(hex: hexes.mid), Color(hex: hexes.lo)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Flat stand-in for the stage, for the strip revealed by pulling the page down.
    var stageTop: Color { Color(hex: hexes.mid) }

    /// The world's colour as ink on a card. Lighter in Dark Mode so it still reads.
    var ink: Color {
        switch self {
        case .charge: return Color(light: "#10794A", dark: "#5FD39A")
        case .rest:   return Color(light: "#4A41B4", dark: "#A9A2FF")
        case .effort: return Color(light: "#B9480C", dark: "#FF9A57")
        case .body:   return Color(light: "#C81F46", dark: "#FF86A3")
        case .strap:  return Color(light: "#363A41", dark: "#C9CDD4")
        }
    }

    /// A pale wash of the world, for icon discs.
    var wash: Color {
        switch self {
        case .charge: return Color(light: "#E2F4E9", dark: "#16301F")
        case .rest:   return Color(light: "#EAE8FB", dark: "#24214A")
        case .effort: return Color(light: "#FDEBDD", dark: "#3A2415")
        case .body:   return Color(light: "#FCE4EA", dark: "#3C1A25")
        case .strap:  return Color(light: "#E9EAEE", dark: "#2B2D33")
        }
    }

    // MARK: Dial materials

    private static func ui(_ hex: String) -> UIColor { UIColor(Color(hex: hex)) }

    /// Fins that are not standing: the stage's own colour, a touch lighter.
    var lowFin: UIColor {
        switch self {
        case .charge: return Self.ui("#1B9A62")
        case .rest:   return Self.ui("#5C53C8")
        case .effort: return Self.ui("#D8631F")
        case .body:   return Self.ui("#C24468")
        case .strap:  return Self.ui("#565B64")
        }
    }

    /// Fins inside today's target band.
    var targetFin: UIColor {
        switch self {
        case .charge: return Self.ui("#8FCFB0")
        case .rest:   return Self.ui("#A9A3E6")
        case .effort: return Self.ui("#EDB494")
        case .body:   return Self.ui("#E6A3B7")
        case .strap:  return Self.ui("#A3A8B1")
        }
    }
}

enum DialInk {
    // The app's own canvas and surface, so a pushed page and the tab it came from are one colour.
    static let page  = NoopVisualStyle.canvas
    static let card  = NoopVisualStyle.surface
    static let ink   = Color(light: "#101114", dark: "#F4F5F7")
    static let quiet = Color(light: "#5F636B", dark: "#A5A9B2")
    static let line  = Color(light: "#E6E6EB", dark: "#3D404A")
    static let track = Color(light: "#E6E7EC", dark: "#40434E")

    /// One colour per sleep stage in the whole app.
    static func stage(_ s: SleepStage) -> Color { StrandPalette.sleepStageColor(s) }
}

enum DialMetric {
    static let cardRadius: CGFloat = 26
    static let sheetRadius: CGFloat = 34
    static let gap: CGFloat = 12
    static let side: CGFloat = 16
    static let control: CGFloat = 44
    /// Room under the last card for the floating tab bar.
    static let bottomRoom: CGFloat = 104
}

// MARK: - Shared pieces

extension View {
    /// The white card every dial screen is built from.
    func dialCard(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .dialLift(RoundedRectangle(cornerRadius: DialMetric.cardRadius, style: .continuous), DialInk.card,
                      shade: 0.10, radius: 12, drop: 8)
    }

    /// A filled shape behind the content that casts the shadow on its own. A shadow put on the whole card is
    /// also cast by every word and chart in it, which leaves grey smudges on the white.
    func dialLift<S: Shape, F: ShapeStyle>(_ shape: S, _ fill: F, shade: Double, radius: CGFloat, drop: CGFloat) -> some View {
        background { shape.fill(fill).shadow(color: .black.opacity(shade), radius: radius, y: drop) }
    }
}

/// Presses in a little under the finger, at once, and lets go softly.
struct DialPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

/// Icon, name, and something on the right: the top line of a card.
struct DialCardHead<Trailing: View>: View {
    let icon: String
    let title: LocalizedStringKey
    let tint: Color
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold)).accessibilityHidden(true)
            Text(title).font(.headline)
            Spacer(minLength: 6)
            trailing().font(.subheadline).foregroundStyle(DialInk.quiet)
        }
        .foregroundStyle(tint)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}

/// Holds a card's place while its data is read, so a page never says "nothing here" before it has looked.
struct DialLoading: View {
    var height: CGFloat = 60
    var body: some View {
        ProgressView().frame(maxWidth: .infinity, minHeight: height).accessibilityLabel("Loading")
    }
}

/// A round wash with an icon in it.
struct DialDisc: View {
    let icon: String
    let world: DialWorld
    var size: CGFloat = 42
    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(world.ink)
            .frame(width: size, height: size)
            .background(world.wash, in: Circle())
            .accessibilityHidden(true)
    }
}

/// One line in a grouped list.
struct DialRowLabel: View {
    let icon: String
    let title: LocalizedStringKey
    var detail: String? = nil
    var tint: Color = DialInk.quiet
    var last = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: icon).font(.system(size: 17, weight: .medium)).foregroundStyle(tint).frame(width: 26)
                .accessibilityHidden(true)
            if typeSize.isAccessibilitySize, let detail {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body).foregroundStyle(DialInk.ink)
                    Text(detail).font(.subheadline).foregroundStyle(DialInk.quiet)
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, 8)
                Spacer(minLength: 8)
            } else {
                Text(title).font(.body).foregroundStyle(DialInk.ink).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if let detail { Text(detail).font(.subheadline).foregroundStyle(DialInk.quiet).lineLimit(1) }
            }
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DialInk.quiet.opacity(0.7))
                .accessibilityHidden(true)
        }
        .frame(minHeight: 50)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(DialInk.line).frame(height: 1).padding(.leading, 39) }
        }
    }
}
#endif
