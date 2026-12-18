#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Today: how charged you are, what to do about it, and the day so far.
struct DialTodayView: View {
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var profile: ProfileStore
    // BLEManager, not AppModel: AppModel republishes with every heartbeat.
    @EnvironmentObject private var ble: BLEManager
    @AppStorage(DayCycleMode.storageKey) private var dayCycleRaw = DayCycleMode.sleepOnset.rawValue
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.hundred.rawValue
    @AppStorage(UnitPrefs.systemKey) private var systemRaw = UnitSystem.metric.rawValue
    @AppStorage(UnitPrefs.temperatureKey) private var temperatureRaw = ""
    @AppStorage(HydrationStore.enabledKey) private var hydrationEnabled = false
    @StateObject private var model = DialDayModel()
    @State private var offset = 0
    @State private var picking = false
    /// The accessibility text sizes: what sits side by side goes one under the other.
    @Environment(\.dynamicTypeSize) private var typeSize
    private var large: Bool { typeSize.isAccessibilitySize }

    private var day: DialDayModel.Day { model.day }
    private var effortScale: EffortScale { UnitPrefs.resolveEffortScale(effortScaleRaw) }

    var body: some View {
        DialPage(world: .charge, reading: reading, onRefresh: refresh, onDayStep: step) {
            dayTitle
            Spacer(minLength: 8)
            DialStageControls()
        } action: {
            if offset == 0 { DialStartButton(world: .charge) }
        } cards: {
            HealthAlertBanner()
            ActiveWorkoutIndicatorSection()
            let pair = large ? AnyLayout(VStackLayout(spacing: DialMetric.gap))
                             : AnyLayout(HStackLayout(alignment: .top, spacing: DialMetric.gap))
            pair { restCard; effortCard }
                .fixedSize(horizontal: false, vertical: true)
            heartCard
            bodyCard
            if offset == 0 {
                JournalReminderCard()
                AutoWorkoutCard()
            }
            if model.loaded { DialFigureCards(figures: day.figures, missing: day.isToday ? day.missing : []) }
        }
        .sensoryFeedback(.selection, trigger: offset)
        .task(id: "\(repo.refreshSeq)-\(offset)-\(dayCycleRaw)-\(hydrationEnabled)") { await load() }
    }

    // MARK: Stage

    private var reading: DialReading {
        let pct = day.charge.pct
        let verdict = DialLogic.verdict(level: day.readiness?.level ?? .insufficient, charge: pct)
        // The first nights count up to a baseline; the fins show how far along that is, lying low, so it
        // cannot be taken for a score.
        if case .calibrating(let nights) = day.charge {
            let need = Baselines.minNightsSeed, have = min(max(0, nights), need)
            return DialReading(text: "\(have)/\(need)", label: String(localized: "nights"),
                               target: have > 0 ? 0...(Double(have) / Double(need) * 100) : nil,
                               verdict: model.loaded ? DialLogic.title(verdict) : " ",
                               detail: String(localized: "Charge starts after \(need) nights"))
        }
        return DialReading(score: pct,
                           text: pct.map { String(Int($0.rounded())) }, icon: model.loaded ? "moon.zzz" : nil,
                           label: String(localized: "Charge"),
                           verdict: !model.loaded ? " " : day.isToday ? DialLogic.title(verdict) : DialLogic.pastTitle(charge: pct),
                           detail: detail)
    }

    /// Says whose number this is when it is not today's own, before it says anything else.
    private var detail: String? {
        switch day.charge {
        case .scored(let pct):
            return DialLogic.comparison(today: pct, yesterday: day.previousCharge, isToday: day.isToday)
        case .carried(_, let caption):
            return caption
        case .calibrating, .noData:
            guard model.loaded else { return " " }
            if day.isToday { return String(localized: "Wear the strap tonight for a score") }
            return day.night == nil ? String(localized: "No night recorded") : String(localized: "Not enough to score that night")
        }
    }

    private var dayTitle: some View {
        Button { picking = true } label: {
            Text(titleText).font(.system(.largeTitle, weight: .bold)).tracking(-0.8)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Pick a day")
        .popover(isPresented: $picking) {
            DatePicker("", selection: pickedDay, in: ...Repository.logicalDay(Date()), displayedComponents: [.date])
                .datePickerStyle(.graphical).labelsHidden().tint(DialWorld.charge.ink)
                .padding(12).frame(minWidth: 320, minHeight: 360)
                .presentationCompactAdaptation(.popover)
        }
    }

    /// Names the day whose numbers are on screen, not the one still being read, so the two always agree.
    private var titleText: String {
        let shown = model.loaded ? day.offset : offset
        switch shown {
        case 0: return String(localized: "Today")
        case 1: return String(localized: "Yesterday")
        default:
            let date = Calendar.current.date(byAdding: .day, value: -shown, to: Repository.logicalDay(Date())) ?? Date()
            return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(AppLanguage.activeLocale))
        }
    }

    private var pickedDay: Binding<Date> {
        Binding(get: { Calendar.current.date(byAdding: .day, value: -offset, to: Repository.logicalDay(Date())) ?? Date() },
                set: { date in
                    offset = min(DialDayModel.maxOffset(repo: repo),
                                 LiquidTodayView.pickedDayOffset(pickedDate: date, anchorLogicalDay: Repository.logicalDay(Date())))
                    picking = false
                })
    }

    private func step(_ delta: Int) {
        offset = LiquidTodayView.clampedDayOffset(current: offset, delta: delta, maxOffset: DialDayModel.maxOffset(repo: repo))
    }

    private func load() async {
        await model.load(repo: repo, profile: profile, offset: offset, mode: DayCycleMode.persisted(dayCycleRaw), figures: true)
    }

    private func refresh() async {
        ble.syncNow()
        await repo.refresh()
        await load()
    }

    // MARK: Cards

    private var restCard: some View {
        NavigationLink(value: TabRoute.metric(HeroRingMetric.rest)) {
            VStack(alignment: .leading, spacing: 8) {
                DialCardHead(icon: "moon", title: "Rest", tint: DialWorld.rest.ink) {
                    Text(DialLogic.duration(minutes: day.night?.stages.asleep) ?? "")
                }
                bigNumber(day.rest.map { String(Int($0.rounded())) })
                Spacer(minLength: 0)
                if let night = day.night {
                    DialNightStrip(intervals: night.intervals)
                } else {
                    Text(model.loaded ? String(localized: "No night recorded") : " ").font(.subheadline).foregroundStyle(DialInk.quiet).frame(height: 50, alignment: .bottom)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .dialCard()
        }
        .buttonStyle(DialPress())
    }

    private var effortCard: some View {
        let target = DialLogic.effortTarget(charge: day.charge.pct, level: day.readiness?.level ?? .insufficient)
        return NavigationLink(value: TabRoute.metric(HeroRingMetric.effort)) {
            VStack(alignment: .leading, spacing: 8) {
                DialCardHead(icon: "figure.run", title: "Effort", tint: DialWorld.effort.ink) {
                    Text(day.isToday ? DialEffortWords.short(day.effort, target: target, scale: effortScale) : "")
                }
                bigNumber(day.effort.map { DialEffortWords.number($0, scale: effortScale) })
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 7) {
                    DialEffortBar(effort: day.effort, target: target)
                    Text(target.map { DialEffortWords.band($0, scale: effortScale) } ?? " ")
                        .font(.footnote).foregroundStyle(DialInk.quiet)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .frame(height: 50, alignment: .bottom)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .dialCard()
        }
        .buttonStyle(DialPress())
    }

    private var heartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            NavigationLink(value: TabRoute.fullDayChart) {
                VStack(alignment: .leading, spacing: 10) {
                    DialCardHead(icon: "heart", title: "Heart rate", tint: DialWorld.body.ink) { DialLiveBeat(isToday: day.isToday) }
                    if !model.loaded {
                        DialLoading()
                    } else if day.bars.isEmpty {
                        Text(day.isToday ? "Your heart rate fills in as the strap syncs" : "No heart rate that day")
                            .font(.subheadline).foregroundStyle(DialInk.quiet)
                            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                    } else {
                        DialHeartStrip(bars: day.bars, dayStart: day.midnight, workouts: day.workouts.map { $0.startTs...max($0.startTs, $0.endTs) })
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DialPress())
            .accessibilityHint("Opens the full-day heart rate timeline")
            let beats = numbers(.heart, else: .tab(.fullDayChart))
            if !beats.isEmpty { DialCells(cells: beats) }
        }
        .dialCard()
    }

    private func numbers(_ card: DialMeasure.Card, else page: DialGo) -> [DialCell] {
        day.figures.filter { $0.measure.card == card }
            .map { DialFigureCards.cell($0, else: page, systemRaw: systemRaw, temperatureRaw: temperatureRaw) }
    }

    /// The five vitals as the Body tab reads them, then stress and mood, and a vital only another source has.
    private func vitalCells(_ normal: [BodyVitalReading], shown: [BodyVitalReading]) -> [DialCell] {
        let read = Set(shown.map(\.dialMetricKey))
        var out: [DialCell] = normal.map { v in
            DialCell(id: v.key, name: v.dialName, value: v.value.map(v.format) ?? "", unit: v.unit, to: .tab(.metric(v.dialMetricKey)))
        }
        for c in numbers(.vitals, else: .tab(.health)) where !read.contains(c.id) {
            // Stress has a page that shows how the number came about; a mood is logged in the journal.
            var to = c.to
            if c.id == "stress" { to = .tab(.stress) } else if c.id == "mood" { to = .dial(.screen(.insights)) }
            out.append(DialCell(id: c.id, name: c.name, value: c.value, unit: c.unit, to: to))
        }
        return out
    }

    @ViewBuilder private var bodyCard: some View {
        let shown = day.vitals.filter { $0.value != nil && $0.key != "spo2raw" }
        let off = shown.filter(\.isOff)
        let cells = vitalCells(shown.filter { !$0.isOff }.sorted { Self.rank($0) < Self.rank($1) }, shown: shown)
        if !shown.isEmpty || !cells.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                if off.isEmpty, !shown.isEmpty {
                    HStack(spacing: 12) {
                        DialDisc(icon: "checkmark", world: .charge)
                        Text("Everything in your usual range").font(.headline).foregroundStyle(DialInk.ink)
                    }
                }
                ForEach(off) { v in
                    NavigationLink(value: TabRoute.metric(v.dialMetricKey)) {
                        HStack(spacing: 12) {
                            DialDisc(icon: v.dialIcon, world: .effort)
                            Text(v.dialSentence).font(.headline).foregroundStyle(DialInk.ink).multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Text(v.value.map(v.format) ?? "").font(.title3.bold()).foregroundStyle(DialWorld.effort.ink).monospacedDigit()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(DialPress())
                }
                if !cells.isEmpty { DialCells(cells: cells) }
            }
            .dialCard(padding: 18)
        }
    }

    private static func rank(_ v: BodyVitalReading) -> Int {
        ["hrv", "rhr", "resp", "skin", "spo2"].firstIndex(of: v.key) ?? 9
    }

    private func bigNumber(_ text: String?) -> some View {
        Text(text ?? " ").font(.system(size: 42, weight: .bold)).tracking(-1.6)
            .foregroundStyle(DialInk.ink).lineLimit(1).minimumScaleFactor(0.6)
            .contentTransition(.numericText())
    }
}

/// The beat right now, or just the way in when the strap is not streaming. Its own view, so a heartbeat
/// redraws two words and not the page.
struct DialLiveBeat: View {
    @EnvironmentObject private var live: LiveState
    let isToday: Bool
    var body: some View {
        if isToday, live.connected, let hr = live.heartRate, hr > 0 {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: "\(hr)").font(.title2.bold()).foregroundStyle(DialInk.ink).monospacedDigit()
                    .contentTransition(.numericText()).animation(.snappy, value: hr)
                Text("now")
            }
        } else {
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DialInk.quiet.opacity(0.7))
                .accessibilityHidden(true)
        }
    }
}

/// Effort printed the way the person chose to see it: 0 to 100, or 0 to 21.
@MainActor
enum DialEffortWords {
    static func number(_ stored: Double, scale: EffortScale) -> String {
        scale == .whoop ? UnitFormatter.effortDisplay(stored, scale: scale) : String(Int(stored.rounded()))
    }

    static func band(_ t: ClosedRange<Double>, scale: EffortScale) -> String {
        let lo = UnitFormatter.effortValue(t.lowerBound, scale: scale), hi = UnitFormatter.effortValue(t.upperBound, scale: scale)
        if t.lowerBound <= 0 { return String(localized: "under \(Int(hi.rounded()))") }
        return String(localized: "\(Int(lo.rounded())) to \(Int(hi.rounded()))")
    }

    /// The same answer as `remaining`, short enough for half a phone's width: "13 over".
    static func short(_ effort: Double?, target: ClosedRange<Double>?, scale: EffortScale) -> String {
        guard let target, let effort, case .above = DialLogic.effortState(effort, target: target) else {
            return remaining(effort, target: target, scale: scale)
        }
        return String(localized: "\(number(effort - target.upperBound, scale: scale)) over")
    }

    static func remaining(_ effort: Double?, target: ClosedRange<Double>?, scale: EffortScale) -> String {
        guard let target else { return "" }
        switch DialLogic.effortState(effort ?? 0, target: target) {
        case .below(let gap): return String(localized: "\(number(gap, scale: scale)) to go")
        case .inside:         return String(localized: "On target")
        case .above:          return String(localized: "Past target")
        }
    }
}
#endif
