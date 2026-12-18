#if os(iOS)
import SwiftUI
import StrandDesign

// MARK: - The stage
//
// The top half of every tab: title and controls, the dial with its number, the verdict, and one thing to
// do about it. `DialPage` puts the cards below it on a rounded sheet and owns scrolling and refresh.

struct DialReading: Equatable {
    /// 0 to 100, or nil when there is no honest score to draw.
    var score: Double?
    /// The number as printed, nil when there is none. Effort can be shown on a 0 to 21 scale while the fins
    /// stay out of 100.
    var text: String?
    /// Stands in the dial when there is no number. Nil while the number is still being looked up.
    var icon: String?
    var label: String
    var target: ClosedRange<Double>? = nil
    var verdict: String
    var detail: String?
}

/// Where the page has scrolled to, so the strip behind the clock can match what is under it.
private struct DialScroll: Equatable {
    var stage: CGFloat = 0
    var sheet: CGFloat = .greatestFiniteMagnitude
}

private struct DialScrollKey: PreferenceKey {
    static let defaultValue = DialScroll()
    static func reduce(value: inout DialScroll, nextValue: () -> DialScroll) {
        let n = nextValue()
        value = DialScroll(stage: min(value.stage, n.stage), sheet: min(value.sheet, n.sheet))
    }
}

private enum DialCover { case none, stage, page }

struct DialPage<Title: View, Action: View, Cards: View>: View {
    let world: DialWorld
    let reading: DialReading
    var onRefresh: () async -> Void
    /// Horizontal flick on the stage: +1 is a day older, -1 a day newer. Nil where days do not apply.
    var onDayStep: ((Int) -> Void)? = nil
    @ViewBuilder var title: () -> Title
    @ViewBuilder var action: () -> Action
    @ViewBuilder var cards: () -> Cards

    @Environment(\.scrollToTopSignal) private var scrollToTopSignal
    @State private var cover = DialCover.none
    private static var space: String { "dial.scroll" }
    private static var topID: String { "dial.top" }
    private static var bottomID: String { "dial.bottom" }

    var body: some View {
        GeometryReader { geo in
            let k = min(geo.size.width, 500) / 440
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: 0).id(Self.topID)
                        DialStage(world: world, reading: reading, scale: k, safeTop: geo.safeAreaInsets.top,
                                  title: title, action: action)
                            .background(GeometryReader { g in
                                Color.clear.preference(key: DialScrollKey.self,
                                                       value: DialScroll(stage: g.frame(in: .named(Self.space)).minY))
                            })
                            .contentShape(Rectangle())
                            .simultaneousGesture(dayFlick, including: onDayStep == nil ? .subviews : .all)
                        VStack(spacing: DialMetric.gap) {
                            cards()
                            Color.clear.frame(height: 0).id(Self.bottomID)
                        }
                            .padding(.horizontal, DialMetric.side)
                            .padding(.top, 16)
                            .padding(.bottom, DialMetric.bottomRoom)
                            .frame(maxWidth: 700)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: geo.size.height * 0.55, alignment: .top)
                            .background(GeometryReader { g in
                                Color.clear.preference(key: DialScrollKey.self,
                                                       value: DialScroll(sheet: g.frame(in: .named(Self.space)).minY))
                            })
                            .background(
                                DialInk.page,
                                in: UnevenRoundedRectangle(topLeadingRadius: DialMetric.sheetRadius,
                                                           topTrailingRadius: DialMetric.sheetRadius,
                                                           style: .continuous))
                    }
                    .background(world.stage)
                }
                .coordinateSpace(name: Self.space)
                .onPreferenceChange(DialScrollKey.self) { at in
                    let next: DialCover = at.sheet < geo.safeAreaInsets.top + 8 ? .page : (at.stage < -6 ? .stage : .none)
                    if next != cover { cover = next }
                }
                .overlay(alignment: .top) { clockStrip(height: geo.safeAreaInsets.top + 12) }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .refreshable { await onRefresh() }
                // Pulling down shows more stage; running off the end shows more page.
                .background {
                    VStack(spacing: 0) { world.stageTop; DialInk.page }.ignoresSafeArea()
                }
                .ignoresSafeArea(edges: .top)
                #if DEBUG
                // Screenshots only: `--dial-bottom` shows the end of the page, `--dial-down 2` two screens down.
                .task {
                    let args = CommandLine.arguments
                    let down = args.firstIndex(of: "--dial-down").flatMap { $0 + 1 < args.count ? Double(args[$0 + 1]) : nil }
                    guard down != nil || args.contains("--dial-bottom") else { return }
                    for _ in 0..<8 {
                        try? await Task.sleep(nanoseconds: 1_000_000_000)
                        if let down {
                            proxy.scrollTo(Self.topID, anchor: UnitPoint(x: 0.5, y: -0.8 * down))
                        } else {
                            proxy.scrollTo(Self.bottomID, anchor: .bottom)
                        }
                    }
                }
                #endif
                .onChange(of: scrollToTopSignal) { _, _ in
                    withAnimation(.spring(response: 0.4, dampingFraction: 1)) { proxy.scrollTo(Self.topID, anchor: .top) }
                }
            }
        }
    }

    /// Keeps the clock readable once the page moves: the stage's colour while the stage is under it, the
    /// page's once the cards are.
    private func clockStrip(height: CGFloat) -> some View {
        Rectangle()
            .fill(cover == .page ? DialInk.page : world.stageTop)
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7),
                                         .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
            .frame(height: height)
            .opacity(cover == .none ? 0 : 1)
            .animation(.easeOut(duration: 0.16), value: cover)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var dayFlick: some Gesture {
        DragGesture(minimumDistance: 24).onEnded { v in
            let dx = v.translation.width, dy = v.translation.height
            guard abs(dx) > 50, abs(dx) > abs(dy) * 1.5 else { return }
            onDayStep?(dx > 0 ? 1 : -1)
        }
    }
}

private struct DialStage<Title: View, Action: View>: View {
    let world: DialWorld
    let reading: DialReading
    let scale: CGFloat
    let safeTop: CGFloat
    @ViewBuilder var title: () -> Title
    @ViewBuilder var action: () -> Action

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionState = NoopMotionState.shared
    @State private var replay = 0
    @State private var counted: Double = 0

    private var still: Bool { motionState.poseStill(reduceMotion) }
    private var lit: Int { DialLogic.litFins(reading.score) }
    private var targetFins: ClosedRange<Int>? {
        reading.target.map { Int($0.lowerBound.rounded())...max(Int($0.lowerBound.rounded()), Int($0.upperBound.rounded()) - 1) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) { title() }
                .frame(height: DialMetric.control)
                .padding(.horizontal, 20)
            dial.frame(height: 262 * scale)
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(reading.verdict)
                        .font(.system(.title, weight: .bold)).tracking(-0.5)
                        .lineLimit(2).minimumScaleFactor(0.8)
                    if let detail = reading.detail {
                        Text(detail).font(.callout).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                action()
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .padding(.top, safeTop)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        // The scene is larger than the space the dial is given, so its shadows are never cut.
        .background(alignment: .top) {
            ScoreDial(lit: lit, target: targetFins, world: world, still: still, replay: replay)
                .frame(width: 440 * scale, height: 500 * scale)
                .offset(y: safeTop - 46 * scale)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        // The system colours the clock by what is behind it. A little shade at the very top keeps it white
        // on every world, not only the darker two.
        .background(alignment: .top) {
            LinearGradient(colors: [.black.opacity(0.22), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: safeTop + 44)
        }
        .clipped()
        .onAppear { count(from: 0) }
        .onChange(of: reading.score) { _, _ in count(from: 0) }
        .onChange(of: replay) { _, _ in count(from: 0) }
    }

    private var dial: some View {
        Button { if !still, lit > 0 { replay += 1 } } label: {
            VStack(spacing: 2) {
                if let text = reading.text {
                    DialCount(value: counted, goal: reading.score ?? 0, text: text)
                        .font(.system(size: 88 * scale, weight: .bold)).tracking(-4 * scale)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .frame(width: 190 * scale)
                } else {
                    Group {
                        if let icon = reading.icon { Image(systemName: icon).font(.system(size: 50 * scale, weight: .semibold)) } else { Color.clear }
                    }
                    .frame(height: 84 * scale)
                }
                Text(reading.label).font(.headline)
            }
            .offset(y: 16 * scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(reading.label), \(reading.text ?? String(localized: "no score yet"))"))
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// Runs the number up beside the rising fins, with a soft tick under the finger as they stand.
    private func count(from start: Double) {
        let goal = reading.score ?? 0
        guard !still, goal > 0 else { counted = goal; return }
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { counted = start }
        withAnimation(.timingCurve(0.16, 0.84, 0.44, 1, duration: ScoreDial.sweep)) { counted = goal }
        DialTick.sweep(lit: lit)
    }
}

/// The number while it counts. At rest it is exactly the printed text, so it never shows a rounding of
/// its own.
private struct DialCount: View, Animatable {
    var value: Double
    let goal: Double
    let text: String

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        // Scales whatever is printed (72, or 15.1 on the 0 to 21 axis) by how far the sweep has come.
        if goal > 0, value < goal - 0.01, let printed = Double(text.replacingOccurrences(of: ",", with: ".")) {
            let now = printed * max(0, value) / goal
            Text(text.contains(where: { $0 == "." || $0 == "," }) ? String(format: "%.1f", now) : String(Int(now.rounded())))
        } else {
            Text(text)
        }
    }
}

@MainActor
private enum DialTick {
    private static var running: Task<Void, Never>?

    /// About a dozen light ticks across the sweep and one firm one as it lands.
    static func sweep(lit: Int) {
        running?.cancel()
        guard lit > 0 else { return }
        let soft = UIImpactFeedbackGenerator(style: .soft)
        let land = UIImpactFeedbackGenerator(style: .rigid)
        soft.prepare(); land.prepare()
        running = Task {
            var at = 0.0
            for i in stride(from: 0, to: lit, by: 7) {
                let due = DialLogic.riseStart(i, lit: lit) * ScoreDial.sweep
                try? await Task.sleep(nanoseconds: UInt64(max(0, due - at) * 1_000_000_000))
                if Task.isCancelled { return }
                at = due
                soft.impactOccurred(intensity: 0.45)
            }
            try? await Task.sleep(nanoseconds: UInt64(max(0, ScoreDial.sweep - at) * 1_000_000_000))
            if !Task.isCancelled { land.impactOccurred(intensity: 0.8) }
        }
    }
}

// MARK: - Controls on the stage

/// The white pill beside the verdict.
struct DialActionLabel: View {
    let icon: String
    let title: String
    let world: DialWorld
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold))
            Text(title).font(.headline)
        }
        .foregroundStyle(world.stageTop)
        .lineLimit(1)
        .padding(.horizontal, 18)
        .frame(minHeight: 52)
        .dialLift(Capsule(), Color.white, shade: 0.25, radius: 10, drop: 8)
        .fixedSize()
    }
}

/// A quiet round control at the top of the stage.
struct DialStageIcon: View {
    let icon: String
    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 17, weight: .semibold))
            .frame(width: DialMetric.control, height: DialMetric.control)
            .background(.white.opacity(0.18), in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
            .contentShape(Circle())
    }
}

/// Coach, add, strap, settings: the same controls at the top right of every tab.
struct DialStageControls: View {
    @EnvironmentObject private var router: NavRouter
    @AppStorage("noop.coachEnabled") private var coachEnabled = true

    var body: some View {
        if coachEnabled {
            Button { router.openCoach() } label: { DialStageIcon(icon: "bubble.left") }
                .buttonStyle(DialPress()).accessibilityLabel("Ask the coach")
        }
        Button { router.requestQuickActions() } label: { DialStageIcon(icon: "plus") }
            .buttonStyle(DialPress()).accessibilityLabel("Quick actions")
        NavigationLink(value: DialRoute.strap) { DialStrapChip() }
            .buttonStyle(DialPress())
        NavigationLink(value: DialRoute.settings) { DialStageIcon(icon: "gearshape") }
            .buttonStyle(DialPress()).accessibilityLabel("Settings")
    }
}

/// Battery at a glance, as a ring around the strap. Its own view because `LiveState` changes every second while the strap streams.
/// The charge comes from `StrapBatteryDisplay`, so a stale or wrong-device reading is never shown here.
private struct DialStrapChip: View {
    @EnvironmentObject private var live: LiveState

    private var battery: LiquidTodayView.StrapBatteryDisplay {
        .resolve(activeIsWhoop: live.activeIsWhoop, connected: live.connected, batteryPct: live.batteryPct,
                 charging: live.charging, ringPct: live.ouraBatteryPct, ringCharging: live.ouraWearState == .charging)
    }

    private var level: Double? {
        if case .charge(let pct, _, _) = battery { return min(100, max(0, pct)) }
        return nil
    }

    private var icon: String {
        if live.backfilling { return "arrow.triangle.2.circlepath" }
        switch battery {
        // Nearly empty has to show without reading the ring.
        case .charge(let pct, let charging, _): return charging ? "bolt.fill" : pct <= 20 ? "battery.25percent" : "applewatch.side.right"
        case .pending(let charging):      return charging ? "bolt.fill" : "applewatch.side.right"
        case .offline:                    return "applewatch.slash"
        case .notActiveDevice:            return "applewatch.side.right"
        }
    }

    private var spoken: String {
        if live.backfilling { return String(localized: "Strap, syncing") }
        if let level { return String(localized: "Strap, battery \(Int(level.rounded()))%") }
        return live.connected ? String(localized: "Strap, connected") : String(localized: "Strap, not connected")
    }

    var body: some View {
        DialStageIcon(icon: icon)
            .overlay {
                if let level {
                    Circle().inset(by: 1.25).stroke(.white.opacity(0.22), lineWidth: 2.5)
                    Circle().inset(by: 1.25).trim(from: 0, to: level / 100)
                        .stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
    }
}

/// Starts a workout, or returns to the one running. Its own view because `AppModel` republishes with
/// every heartbeat.
struct DialStartButton: View {
    @EnvironmentObject private var model: AppModel
    let world: DialWorld
    @State private var choosing = false
    @State private var working = false

    var body: some View {
        let running = model.activeWorkout != nil
        Button { if running { working = true } else { choosing = true } } label: {
            DialActionLabel(icon: running ? "timer" : "figure.run",
                            title: running ? String(localized: "Resume") : String(localized: "Start"), world: world)
        }
        .buttonStyle(DialPress())
        .accessibilityLabel(running ? "View the active workout" : "Start a workout")
        .sheet(isPresented: $working) {
            LiveWorkoutView(onClose: { working = false }).environmentObject(model.live)
        }
        .workoutSelectionCover(isPresented: $choosing) {
            StartWorkoutSheet { name in
                model.startWorkout(sport: name)
                working = true
            }
        }
    }
}
#endif
