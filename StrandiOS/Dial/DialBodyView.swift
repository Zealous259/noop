#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Body: the slow picture. Vitality on the stage, then vitals, stress, the weekly ages, and the tools for
/// working out what moves them.
struct DialBodyView: View {
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var profile: ProfileStore
    @EnvironmentObject private var ble: BLEManager
    @AppStorage(DayCycleMode.storageKey) private var dayCycleRaw = DayCycleMode.sleepOnset.rawValue
    @AppStorage(HydrationStore.enabledKey) private var hydrationEnabled = false
    @StateObject private var model = DialDayModel()
    @State private var vitality: Double?
    /// Vitality, the ages and stress are read after the day itself; until then none of them is "missing".
    @State private var ready = false
    /// The accessibility text sizes: what sits side by side goes one under the other.
    @Environment(\.dynamicTypeSize) private var typeSize
    private var large: Bool { typeSize.isAccessibilitySize }
    @State private var fitnessAge: Double?
    @State private var vo2: Double?
    @State private var stress: [DaytimeStress.HourPoint] = []

    private var vitals: [BodyVitalReading] { model.day.vitals.filter { $0.key != "spo2raw" } }

    var body: some View {
        DialPage(world: .body, reading: reading, onRefresh: refresh) {
            Text("Body").font(.system(.largeTitle, weight: .bold)).tracking(-0.8).lineLimit(1)
            Spacer(minLength: 8)
            DialStageControls()
        } action: {
            NavigationLink(value: DialRoute.trends) {
                DialActionLabel(icon: "chart.line.uptrend.xyaxis", title: String(localized: "Trends"), world: .body)
            }
            .buttonStyle(DialPress())
        } cards: {
            HealthAlertBanner()
            vitalsCard
            stressCard
            ages
            MenstrualCycleHomeCard()
            understand
            records
        }
        .task(id: "\(repo.refreshSeq)-\(dayCycleRaw)") { await reload() }
    }

    private var reading: DialReading {
        let off = vitals.filter(\.isOff)
        let read = vitals.contains { $0.value != nil }
        let verdict: String
        if !model.loaded { verdict = " " } else if !read { verdict = String(localized: "No readings yet") }
        else if off.isEmpty { verdict = String(localized: "All as usual") }
        else if off.count == 1 { verdict = off[0].dialSentence }
        else { verdict = String(localized: "\(off.count) things are off") }
        return DialReading(score: vitality, text: vitality.map { String(Int($0.rounded())) }, icon: ready ? "calendar" : nil,
                           label: String(localized: "Vitality"), verdict: verdict,
                           detail: ready ? (vitality == nil ? String(localized: "Vitality starts after a week")
                                                                   : String(localized: "Vitality updates every week")) : " ")
    }

    private func reload() async {
        guard repo.loaded else { return }
        await model.load(repo: repo, profile: profile, offset: 0, mode: DayCycleMode.persisted(dayCycleRaw))
        async let v = repo.exploreSeries(key: "vitality", source: "my-whoop")
        async let f = repo.exploreSeries(key: "fitness_age", source: "my-whoop")
        async let o = repo.exploreSeries(key: "vo2max_est", source: "my-whoop")
        vitality = await v.last?.value
        fitnessAge = await f.last?.value
        vo2 = await o.last?.value
        stress = await StressDayCurve.today(repo: repo, personalBaseline: PuffinExperiment.stressPersonalBaselineEnabled)?.result.timeline ?? []
        ready = true
    }

    private func refresh() async {
        ble.syncNow()
        await repo.refresh()
        await reload()
    }

    // MARK: Cards

    private var vitalsCard: some View {
        let rows = ["hrv", "rhr", "resp", "skin", "spo2"].compactMap { k in vitals.first { $0.key == k } }
        return VStack(spacing: 0) {
            if rows.isEmpty { DialLoading(height: 240) }
            ForEach(Array(rows.enumerated()), id: \.element.id) { i, v in
                NavigationLink(value: TabRoute.metric(v.dialMetricKey)) { vitalRow(v, last: i == rows.count - 1) }
                    .buttonStyle(DialPress())
            }
        }
        .padding(.vertical, -6)
        .dialCard()
    }

    private func vitalRow(_ v: BodyVitalReading, last: Bool) -> some View {
        let tint = v.isOff ? DialWorld.effort.ink : DialWorld.charge.ink
        return HStack(spacing: 12) {
            Image(systemName: v.dialIcon).font(.system(size: 17, weight: .medium)).foregroundStyle(DialInk.quiet).frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(v.dialName).font(.body.weight(.medium)).foregroundStyle(DialInk.ink)
                Text(v.dialWord).font(.footnote.weight(.semibold)).foregroundStyle(v.value == nil ? DialInk.quiet : tint)
            }
            .frame(width: large ? nil : 92, alignment: .leading)
            if large { Spacer(minLength: 8) } else { DialSpark(values: v.sparkline ?? [], tint: tint).frame(height: 34) }
            (Text(v.value.map(v.format) ?? "··").font(.title3.bold()).foregroundStyle(DialInk.ink)
                + Text(verbatim: v.value == nil ? "" : " \(v.unit)").font(.footnote).foregroundStyle(DialInk.quiet))
                .lineLimit(1).minimumScaleFactor(0.7).monospacedDigit()
                .frame(width: large ? nil : 84, alignment: .trailing)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(DialInk.line).frame(height: 1) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(v.dialName), \(v.formattedValue ?? String(localized: "no reading")), \(v.dialWord)"))
    }

    private var stressCard: some View {
        let scored = stress.compactMap(\.level)
        return NavigationLink(value: TabRoute.stress) {
            VStack(alignment: .leading, spacing: 14) {
                DialCardHead(icon: "bolt.heart", title: "Stress today", tint: DialWorld.body.ink) {
                    Text(scored.last.map(Self.stressWord) ?? "")
                }
                if !ready {
                    DialLoading(height: 48)
                } else if scored.isEmpty {
                    Text("Builds through the day from your heart rate").font(.subheadline).foregroundStyle(DialInk.quiet)
                } else {
                    DialStressBars(hours: stress)
                }
            }
            .dialCard(padding: 18)
        }
        .buttonStyle(DialPress())
    }

    private static func stressWord(_ level: Double) -> String {
        switch level {
        case ..<1: return String(localized: "Low")
        case 1..<2: return String(localized: "Medium")
        default: return String(localized: "High")
        }
    }

    /// Only the ones with a number: an empty tile says nothing.
    @ViewBuilder private var ages: some View {
        let charge = model.day.charge.pct
        if fitnessAge != nil || vo2 != nil || charge != nil {
            HStack(spacing: 10) {
                if let fitnessAge { tile("Fitness age", fitnessAgeBoundSymbol(fitnessAge) + String(Int(fitnessAge.rounded())), "fitness_age") }
                if let vo2 { tile("VO₂ max", String(Int(vo2.rounded())), "vo2max_est") }
                if let charge { tile("Charge", String(Int(charge.rounded())), HeroRingMetric.charge) }
            }
        }
    }

    private func tile(_ name: LocalizedStringKey, _ value: String, _ key: String) -> some View {
        NavigationLink(value: TabRoute.metric(key)) {
            VStack(alignment: .leading, spacing: 10) {
                Text(name).font(.subheadline.weight(.medium)).foregroundStyle(DialInk.quiet).lineLimit(1).minimumScaleFactor(0.7)
                Text(verbatim: value).font(.system(size: 30, weight: .bold)).tracking(-1).foregroundStyle(DialInk.ink).lineLimit(1)
            }
            .dialCard(padding: 14)
        }
        .buttonStyle(DialPress())
    }

    private var understand: some View {
        VStack(spacing: 0) {
            row("wand.and.sparkles", "What moves you", .insightsHub)
            row("square.and.pencil", "Journal and insights", .insights)
            row("rectangle.split.2x1", "Compare two things", .compare)
            row("square.grid.2x2", "Explore every metric", .explore)
            row("brain.head.profile", "Daily breakdown", .intelligence, last: true)
        }
        .buttonStyle(DialPress())
        .padding(.vertical, -6)
        .dialCard()
    }

    private var records: some View {
        VStack(spacing: 0) {
            row("heart.text.square", "Health monitor", .health)
            row("books.vertical", "Lab book", .labBook)
            if hydrationEnabled {
                NavigationLink(value: TabRoute.hydration) { DialRowLabel(icon: "waterbottle", title: "Hydration", tint: DialWorld.body.ink) }
            }
            row("waveform.path", "Rhythm", .rhythm, last: true)
        }
        .buttonStyle(DialPress())
        .padding(.vertical, -6)
        .dialCard()
    }

    private func row(_ icon: String, _ title: LocalizedStringKey, _ to: MoreDestination, last: Bool = false) -> some View {
        NavigationLink(value: DialRoute.screen(to)) { DialRowLabel(icon: icon, title: title, tint: DialWorld.body.ink, last: last) }
    }
}
#endif
