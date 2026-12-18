#if os(iOS)
import SwiftUI
import StrandDesign

// MARK: - Cards of small numbers
//
// How Today prints every metric that has no card of its own: the name, the number, the unit, three across.
// Which numbers there are, and on which card, is `DialMeasures`.

/// Where a number leads. The tab stacks know two kinds of route, and a figure can end in either.
enum DialGo: Hashable {
    case tab(TabRoute)
    case dial(DialRoute)
}

struct DialLink<Label: View>: View {
    let to: DialGo
    @ViewBuilder var label: () -> Label

    var body: some View {
        Group {
            switch to {
            case .tab(let r):  NavigationLink(value: r) { label() }
            case .dial(let r): NavigationLink(value: r) { label() }
            }
        }
        .buttonStyle(DialPress())
    }
}

/// One number: its name above it, its unit beside it.
struct DialCell: Identifiable {
    let id: String
    let name: String
    let value: String
    let unit: String
    let to: DialGo
}

/// Cells three across, or four when three would leave one alone on the last line. Two at the accessibility
/// text sizes.
struct DialCells: View {
    let cells: [DialCell]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let across = typeSize.isAccessibilitySize ? 2 : cells.count > 1 && cells.count % 3 == 1 ? 4 : 3
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: across == 4 ? 4 : 8, alignment: .topLeading), count: across),
                  alignment: .leading, spacing: 14) {
            ForEach(cells) { c in
                DialLink(to: c.to) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(c.name).font(.subheadline).foregroundStyle(DialInk.quiet)
                        (Text(c.value).font(.title3.weight(.semibold)).foregroundStyle(DialInk.ink)
                            + Text(verbatim: c.unit.isEmpty ? "" : " \(c.unit)").font(.footnote).foregroundStyle(DialInk.quiet))
                    }
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// A card's name, leading to the page that has the whole story.
struct DialCardLink: View {
    let icon: String
    let title: LocalizedStringKey
    let tint: Color
    let to: DialGo

    var body: some View {
        DialLink(to: to) {
            HStack(spacing: 0) {
                DialCardHead(icon: icon, title: title, tint: tint) { EmptyView() }
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DialInk.quiet.opacity(0.7))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
    }
}

/// The cards themselves, for the kinds of metric Today has no chart for.
struct DialFigureCards: View {
    let figures: [DialFigure]
    /// Names of what has never had a value; empty when there is nothing to say.
    let missing: [String]
    @AppStorage(UnitPrefs.systemKey) private var systemRaw = UnitSystem.metric.rawValue
    @AppStorage(UnitPrefs.temperatureKey) private var temperatureRaw = ""

    var body: some View {
        card(.sleep, "moon", "Sleep", DialWorld.rest.ink, .tab(.sleep))
        card(.activity, "figure.run", "Activity", DialWorld.effort.ink, .tab(.workouts))
        card(.fitness, "lungs", "Fitness", DialWorld.charge.ink, .dial(.screen(.health)))
        card(.body, "scalemass", "Measurements", DialWorld.body.ink, .dial(.screen(.labBook)))
        card(.food, "fork.knife", "Food", DialWorld.effort.ink, .dial(.setting(.sources)))
        if !missing.isEmpty { notYet }
        VStack(spacing: 0) {
            NavigationLink(value: DialRoute.screen(.explore)) {
                DialRowLabel(icon: "square.grid.2x2", title: "Explore every metric", tint: DialWorld.charge.ink, last: true)
            }
            .buttonStyle(DialPress())
        }
        .padding(.vertical, -6)
        .dialCard()
    }

    @ViewBuilder
    private func card(_ kind: DialMeasure.Card, _ icon: String, _ title: LocalizedStringKey, _ tint: Color, _ to: DialGo) -> some View {
        let cells = figures.filter { $0.measure.card == kind }.map { Self.cell($0, else: to, systemRaw: systemRaw, temperatureRaw: temperatureRaw) }
        if !cells.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                DialCardLink(icon: icon, title: title, tint: tint, to: to)
                DialCells(cells: cells)
            }
            .dialCard(padding: 18)
        }
    }

    private var notYet: some View {
        DialLink(to: .dial(.setting(.sources))) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Not measured yet").font(.headline).foregroundStyle(DialInk.ink)
                    Text(missing.joined(separator: ", ")).font(.subheadline).foregroundStyle(DialInk.quiet)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DialInk.quiet.opacity(0.7))
                    .accessibilityHidden(true)
            }
            .dialCard(padding: 18)
        }
    }

    /// The metric's own page when it has a history there, else the page that shows it for the day.
    static func cell(_ f: DialFigure, else page: DialGo, systemRaw: String, temperatureRaw: String) -> DialCell {
        let system = UnitSystem(rawValue: systemRaw) ?? .metric
        let text = DialMeasures.text(f, system: system, temperature: UnitPrefs.resolveTemperature(system: system, override: temperatureRaw))
        var to = page
        if f.id == "water" {
            to = .tab(.hydration)
        } else if let id = f.page, let colon = id.firstIndex(of: ":") {
            to = .tab(.metricSourced(key: String(id[id.index(after: colon)...]), source: String(id[..<colon])))
        }
        return DialCell(id: f.id, name: f.measure.name, value: text.value, unit: text.unit, to: to)
    }
}
#endif
