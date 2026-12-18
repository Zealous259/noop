#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Sleep: last night, the week behind it, and tonight.
struct DialSleepView: View {
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var profile: ProfileStore
    @EnvironmentObject private var behavior: BehaviorStore
    @EnvironmentObject private var router: NavRouter
    @EnvironmentObject private var ble: BLEManager
    @AppStorage(DayCycleMode.storageKey) private var dayCycleRaw = DayCycleMode.sleepOnset.rawValue
    @StateObject private var model = DialDayModel()
    @State private var ledger: SleepDebtLedger?
    /// The accessibility text sizes: what sits side by side goes one under the other.
    @Environment(\.dynamicTypeSize) private var typeSize
    private var large: Bool { typeSize.isAccessibilitySize }

    private var night: Night? { model.day.night }

    var body: some View {
        DialPage(world: .rest, reading: reading, onRefresh: refresh) {
            Text("Sleep").font(.system(.largeTitle, weight: .bold)).tracking(-0.8).lineLimit(1)
            Spacer(minLength: 8)
            DialStageControls()
        } action: {
            Button { router.openAlarms() } label: {
                DialActionLabel(icon: "alarm", title: alarm.map { AppClock.hourMinute($0) } ?? String(localized: "Alarm"), world: .rest)
            }
            .buttonStyle(DialPress())
            .accessibilityLabel(alarm.map { Text("Alarm set for \(AppClock.hourMinute($0))") } ?? Text("Set an alarm"))
        } cards: {
            nightCard
            weekCard
            if let bed { bedCard(bed) }
            links
        }
        .task(id: "\(repo.refreshSeq)-\(dayCycleRaw)") { await load() }
    }

    // MARK: Stage

    private var reading: DialReading {
        let rest = model.day.rest
        var parts: [String] = []
        if let t = DialLogic.duration(minutes: night?.stages.asleep) { parts.append(t) }
        if let night, let pct = SleepModel.efficiencyPct(night, today: repo.today) {
            parts.append(String(localized: "\(Int(pct.rounded()))% efficient"))
        }
        return DialReading(score: rest, text: rest.map { String(Int($0.rounded())) }, icon: model.loaded ? "moon.zzz" : nil,
                           label: String(localized: "Rest"),
                           verdict: model.loaded ? DialLogic.restTitle(rest) : " ",
                           detail: parts.isEmpty ? (model.loaded ? String(localized: "Last night has not synced yet") : " ")
                                                 : parts.joined(separator: ", "))
    }

    /// The next time the strap will actually buzz, from the same resolver that arms it. Nil when it is off.
    private var alarm: Date? {
        guard behavior.smartAlarmEnabled else { return nil }
        return AppModel.nextSmartAlarmDate(minutes: behavior.smartAlarmMinutes, weekdays: behavior.smartAlarmWeekdays,
                                           overrides: WindDownNudge.perDayWakeOverrides)
    }

    /// When to be asleep by to get the sleep set in Alarms before that alarm.
    private var bed: Date? {
        guard let alarm else { return nil }
        let t = alarm.addingTimeInterval(-Double(WindDownNudge.sleepNeedMinutes) * 60)
        return t > Date() ? t : nil
    }

    private func load() async {
        guard repo.loaded else { return }
        await model.load(repo: repo, profile: profile, offset: 0, mode: DayCycleMode.persisted(dayCycleRaw))
        let sessions = await repo.allSleepSessions()
        ledger = SleepModel.build(SleepModelInputs(days: repo.days, sleeps: repo.sleeps, allSessions: sessions,
                                                   importedSleep: repo.importedSleep,
                                                   habitualMidsleepSec: await repo.habitualMidsleepSec(),
                                                   motionByStart: [:]))?.sleepDebtLedger
    }

    private func refresh() async {
        ble.syncNow()
        await repo.refresh()
        await load()
    }

    // MARK: Cards

    @ViewBuilder private var nightCard: some View {
        NavigationLink(value: TabRoute.sleep) {
            VStack(alignment: .leading, spacing: 16) {
                if let night {
                    HStack {
                        Text(night.onsetText)
                        Spacer()
                        Text(night.wakeText)
                    }
                    .font(.headline).foregroundStyle(DialInk.ink).monospacedDigit()
                    DialNightStrip(intervals: night.intervals, lane: 27, bar: 21)
                    if large {
                        LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                                  alignment: .leading, spacing: 14) { stages(night) }
                    } else {
                        HStack(alignment: .top, spacing: 4) { stages(night) }
                    }
                } else if !model.loaded {
                    DialLoading(height: 196)
                } else {
                    DialCardHead(icon: "moon", title: "Last night", tint: DialWorld.rest.ink) { EmptyView() }
                    Text("Wear the strap to bed and sync in the morning. Your night appears here.")
                        .font(.subheadline).foregroundStyle(DialInk.quiet).fixedSize(horizontal: false, vertical: true)
                }
            }
            .dialCard(padding: 18)
        }
        .buttonStyle(DialPress())
        .accessibilityHint("Opens the full night, where you can correct it")
    }

    @ViewBuilder private func stages(_ night: Night) -> some View {
        stage(.deep, "Deep", night.stages.deep)
        stage(.rem, "REM", night.stages.rem)
        stage(.light, "Light", night.stages.light)
        stage(.awake, "Awake", night.stages.awake)
    }

    private func stage(_ s: SleepStage, _ name: LocalizedStringKey, _ minutes: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 3).fill(DialInk.stage(s)).frame(width: 10, height: 10)
                Text(name).font(.subheadline).foregroundStyle(DialInk.quiet)
            }
            Text(DialLogic.duration(minutes: minutes) ?? "··").font(.body.weight(.semibold)).foregroundStyle(DialInk.ink).monospacedDigit()
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var week: [DialWeekBars.Night] {
        let cal = Calendar.current
        let today = Repository.logicalDay(Date())
        let byDay = Dictionary(repo.days.suffix(14).map { ($0.day, $0.totalSleepMin) }, uniquingKeysWith: { _, b in b })
        return (0..<7).reversed().map { back in
            let date = cal.date(byAdding: .day, value: -back, to: today) ?? today
            let key = Repository.localDayKey(date)
            return .init(id: key, letter: date.formatted(.dateTime.weekday(.narrow).locale(AppLanguage.activeLocale)),
                         minutes: byDay[key] ?? nil, latest: back == 0)
        }
    }

    @ViewBuilder private var weekCard: some View {
        let nights = week
        if nights.contains(where: { $0.minutes != nil }) {
            VStack(alignment: .leading, spacing: 14) {
                DialCardHead(icon: "moon.stars", title: "This week", tint: DialWorld.rest.ink) {
                    if let ledger {
                        Text(ledger.isDebt ? String(localized: "\(DialLogic.duration(minutes: ledger.magnitudeMin) ?? "") owed")
                                           : String(localized: "Nothing owed"))
                    }
                }
                DialWeekBars(nights: nights, need: SleepModel.sleepNeedMin(days: repo.days))
            }
            .dialCard(padding: 18)
        }
    }

    private func bedCard(_ bed: Date) -> some View {
        Button { router.openAlarms() } label: {
            HStack(spacing: 12) {
                DialDisc(icon: "bed.double", world: .rest)
                Text("Asleep by \(AppClock.hourMinute(bed))").font(.headline).foregroundStyle(DialInk.ink)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DialInk.quiet)
            }
            .dialCard(padding: 14)
        }
        .buttonStyle(DialPress())
    }

    private var links: some View {
        VStack(spacing: 0) {
            NavigationLink(value: TabRoute.sleep) { DialRowLabel(icon: "bed.double", title: "Nights, naps and edits", tint: DialWorld.rest.ink) }
            NavigationLink(value: TabRoute.coupled) { DialRowLabel(icon: "circle.hexagongrid", title: "Sleep against effort", tint: DialWorld.rest.ink) }
            NavigationLink(value: DialRoute.screen(.breathe)) { DialRowLabel(icon: "wind", title: "Breathe", tint: DialWorld.rest.ink, last: true) }
        }
        .buttonStyle(DialPress())
        .padding(.vertical, -6)
        .dialCard(padding: 16)
    }
}
#endif
