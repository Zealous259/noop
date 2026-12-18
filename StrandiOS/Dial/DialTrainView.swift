#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Train: what today has taken, what is left of the target, and every way to start.
struct DialTrainView: View {
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var profile: ProfileStore
    @EnvironmentObject private var ble: BLEManager
    @AppStorage(DayCycleMode.storageKey) private var dayCycleRaw = DayCycleMode.sleepOnset.rawValue
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.hundred.rawValue
    @StateObject private var model = DialDayModel()
    @State private var zones: [Double] = []
    @State private var load: [TrainingLoadEngine.Point] = []
    @State private var guided = false
    /// The accessibility text sizes: what sits side by side goes one under the other.
    @Environment(\.dynamicTypeSize) private var typeSize
    private var large: Bool { typeSize.isAccessibilitySize }
    @AppStorage(LiveSessionPrefs.betaKey) private var guidedSessions = true

    private var effortScale: EffortScale { UnitPrefs.resolveEffortScale(effortScaleRaw) }
    private var target: ClosedRange<Double>? {
        DialLogic.effortTarget(charge: model.day.charge.pct, level: model.day.readiness?.level ?? .insufficient)
    }

    var body: some View {
        DialPage(world: .effort, reading: reading, onRefresh: refresh) {
            Text("Train").font(.system(.largeTitle, weight: .bold)).tracking(-0.8).lineLimit(1)
            Spacer(minLength: 8)
            DialStageControls()
        } action: {
            DialStartButton(world: .effort)
        } cards: {
            ActiveWorkoutIndicatorSection()
            starts
            sessionsCard
            if zones.contains(where: { $0 > 0 }) { zonesCard }
            if load.count > 1 { loadCard }
            links
        }
        .liveSessionCover(isPresented: $guided)
        .task(id: "\(repo.refreshSeq)-\(dayCycleRaw)") { await reload() }
    }

    private var reading: DialReading {
        let e = model.day.effort
        let verdict: String
        if !model.loaded { verdict = " " } else if let target {
            verdict = DialEffortWords.remaining(e, target: target, scale: effortScale)
        } else {
            verdict = String(localized: "No target yet")
        }
        return DialReading(score: e, text: e.map { DialEffortWords.number($0, scale: effortScale) }, icon: model.loaded ? "figure.run" : nil,
                           label: String(localized: "Effort"), target: target, verdict: verdict,
                           detail: target.map { String(localized: "Aim for \(DialEffortWords.band($0, scale: effortScale)) today") }
                               ?? (model.loaded ? String(localized: "Your target follows your first Charge") : " "))
    }

    private func reload() async {
        guard repo.loaded else { return }
        await model.load(repo: repo, profile: profile, offset: 0, mode: DayCycleMode.persisted(dayCycleRaw))
        load = Array(TrainingLoadEngine.evaluate(days: repo.days.map { .init(day: $0.day, load: $0.strain) }).points.suffix(42))

        // Seven days of zones: the split a session was imported with, else its own heart rate sorted into
        // the person's zones, which is the rule the workout page follows.
        let since = Int(Date().addingTimeInterval(-7 * 86_400).timeIntervalSince1970)
        var sum = [Double](repeating: 0, count: 5)
        for row in model.day.recentWorkouts where row.startTs >= since {
            let minutes: [Double]?
            if let pct = WorkoutZones.percents(row.zonesJSON) {
                let length = (row.durationS ?? Double(max(0, row.endTs - row.startTs))) / 60
                minutes = pct.map { $0 / 100 * length }
            } else {
                minutes = await repo.workoutZoneMinutes(from: row.startTs, to: row.endTs, zoneSet: profile.hrZoneSet, source: row.source)
            }
            for (i, m) in (minutes ?? []).prefix(5).enumerated() { sum[i] += m }
        }
        zones = sum
    }

    private func refresh() async {
        ble.syncNow()
        await repo.refresh()
        await reload()
    }

    // MARK: Cards

    private var starts: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: large ? 2 : 4), spacing: 10) {
            start("waveform.path.ecg", "Live", .live)
            start("dumbbell", "Lift", .liftLog)
            start("timer", "Intervals", .intervals)
            start("wind", "Breathe", .breathe)
        }
    }

    private func start(_ icon: String, _ name: LocalizedStringKey, _ to: MoreDestination) -> some View {
        NavigationLink(value: DialRoute.screen(to)) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 22, weight: .medium)).foregroundStyle(DialWorld.effort.ink).frame(height: 26)
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(DialInk.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .dialLift(RoundedRectangle(cornerRadius: 22, style: .continuous), DialInk.card, shade: 0.10, radius: 12, drop: 8)
        }
        .buttonStyle(DialPress())
    }

    private var sessionsCard: some View {
        let rows = Array(model.day.recentWorkouts.prefix(4))
        return VStack(spacing: 0) {
            if !model.loaded {
                DialLoading(height: 120)
            } else if rows.isEmpty {
                HStack(spacing: 12) {
                    DialDisc(icon: "figure.run", world: .effort)
                    Text("Your sessions appear here").font(.headline).foregroundStyle(DialInk.ink)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 12)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                NavigationLink(value: DialRoute.workout(start: row.startTs, sport: row.sport, source: row.source)) {
                    HStack(spacing: 13) {
                        DialDisc(icon: sportSymbol(row.sport), world: .effort)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.sport).font(.headline).foregroundStyle(DialInk.ink)
                            Text(line(row)).font(.subheadline).foregroundStyle(DialInk.quiet)
                        }
                        .lineLimit(large ? 3 : 1)
                        Spacer(minLength: 8)
                        Text(row.strain.map { DialEffortWords.number($0, scale: effortScale) } ?? "")
                            .font(.title2.bold()).foregroundStyle(DialInk.ink).monospacedDigit()
                    }
                    .padding(.vertical, 11)
                    .contentShape(Rectangle())
                }
                .buttonStyle(DialPress())
                Rectangle().fill(DialInk.line).frame(height: i < rows.count - 1 ? 1 : 0)
            }
            if !rows.isEmpty {
                Rectangle().fill(DialInk.line).frame(height: 1)
                NavigationLink(value: TabRoute.workouts) { DialRowLabel(icon: "list.bullet", title: "All workouts", last: true) }
                    .buttonStyle(DialPress())
            }
        }
        .padding(.vertical, -6)
        .dialCard()
    }

    private func line(_ row: WorkoutRow) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(row.startTs))
        var parts = [Calendar.current.isDateInToday(date)
                        ? String(localized: "Today \(AppClock.hourMinute(date))")
                        : date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(AppLanguage.activeLocale))]
        if let t = DialLogic.duration(minutes: (row.durationS ?? Double(max(0, row.endTs - row.startTs))) / 60) { parts.append(t) }
        return parts.joined(separator: ", ")
    }

    private var zonesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            DialCardHead(icon: "heart", title: "Zones, 7 days", tint: DialWorld.effort.ink) {
                Text(DialLogic.duration(minutes: zones.reduce(0, +)) ?? "")
            }
            DialZoneBars(minutes: zones)
        }
        .dialCard(padding: 18)
    }

    private var loadCard: some View {
        NavigationLink(value: DialRoute.trends) {
            VStack(alignment: .leading, spacing: 12) {
                DialCardHead(icon: "chart.line.uptrend.xyaxis", title: "Load, 6 weeks", tint: DialWorld.effort.ink) {
                    Text(loadWord)
                }
                DialLoadChart(points: load)
            }
            .dialCard(padding: 18)
        }
        .buttonStyle(DialPress())
    }

    private var loadWord: String {
        guard let p = load.last, p.chronicLoad > 0 else { return "" }
        switch p.acuteLoad / p.chronicLoad {
        case ..<0.8:     return String(localized: "Easing off")
        case 0.8...1.3:  return String(localized: "Supported")
        default:         return String(localized: "Building fast")
        }
    }

    private var links: some View {
        VStack(spacing: 0) {
            if guidedSessions {
                Button { guided = true } label: { DialRowLabel(icon: "shield.lefthalf.filled", title: "Guided session", detail: String(localized: "Beta"), tint: DialWorld.effort.ink) }
            }
            NavigationLink(value: TabRoute.metric(HeroRingMetric.effort)) { DialRowLabel(icon: "flame", title: "Effort over time", tint: DialWorld.effort.ink) }
            NavigationLink(value: TabRoute.coupled) { DialRowLabel(icon: "circle.hexagongrid", title: "Effort against recovery", tint: DialWorld.effort.ink, last: true) }
        }
        .buttonStyle(DialPress())
        .padding(.vertical, -6)
        .dialCard()
    }
}

/// Finds the stored session a link points at, so the navigation path carries an id and not a whole row.
struct DialWorkoutHost: View {
    let start: Int
    let sport: String
    let source: String
    @EnvironmentObject private var repo: Repository
    @State private var row: WorkoutRow?
    @State private var looked = false

    var body: some View {
        Group {
            if let row {
                WorkoutDetailView(row: row, showsDone: false)
            } else if looked {
                ContentUnavailableView("This session is gone", systemImage: "figure.run")
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            row = await repo.workoutRows().first { $0.startTs == start && $0.sport == sport && $0.source == source }
            looked = true
        }
    }
}
#endif
