#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore
import WhoopProtocol

// MARK: - One day, resolved once
//
// Loads what the dial tabs show for a day. It computes no score of its own: each value comes from the same
// repository accessor and the same shared resolver `LiquidTodayView.load()` uses (the Charge carry, the
// freshness gate on Rest, the live Effort floor, the day-cycle window), so the two designs can never print
// different numbers for the same day.

@MainActor
final class DialDayModel: ObservableObject {
    struct Day {
        var key = ""
        var date = Date()
        var isToday = true
        /// Days before today.
        var offset = 0
        var charge: LiquidTodayView.ChargeDisplay = .noData
        var previousCharge: Double?
        var readiness: ReadinessEngine.Readiness?
        var rest: Double?
        var night: Night?
        /// Stored scale, 0 to 100.
        var effort: Double?
        var bars: [DialLogic.HeartBar] = []
        var midnight = 0
        var workouts: [WorkoutRow] = []
        var recentWorkouts: [WorkoutRow] = []
        var vitals: [BodyVitalReading] = []
    }

    @Published private(set) var day = Day()
    @Published private(set) var loaded = false
    private var generation = 0
    /// Today as last loaded by any tab, so the next tab opens filled in and then refreshes.
    private static var latestToday: Day?

    init() {
        let key = Repository.localDayKey(Repository.logicalDay(Date()))
        if let kept = Self.latestToday, Repository.localDayKey(kept.date) == key {
            day = kept
            loaded = true
        }
    }

    func load(repo: Repository, profile: ProfileStore, offset: Int, mode: DayCycleMode) async {
        // Before the store's first read there is nothing to tell apart from an empty one. That read bumps
        // `refreshSeq`, which every tab keys its load on, so this runs again the moment it is done.
        guard repo.loaded else { return }
        generation += 1
        let mine = generation
        let cal = Calendar.current
        let logical = cal.date(byAdding: .day, value: -offset, to: Repository.logicalDay(Date())) ?? Date()
        let isToday = offset == 0
        let key = (isToday ? repo.today?.day : nil) ?? Repository.localDayKey(logical)
        let row = isToday ? (repo.today ?? repo.days.last(where: { $0.day == key }))
                          : repo.days.last(where: { $0.day == key })

        var d = Day()
        d.key = key
        d.date = logical
        d.isToday = isToday
        d.offset = offset
        d.readiness = ReadinessEngine.evaluate(days: repo.days, today: row?.day)

        // Charge, with the carried last-scored night and the honest calibrating state.
        let calibration = isToday
            ? RecoveryScorer.calibrationNights(nightlyHrv: repo.chargeBaselines?.hrvHistory.values ?? [],
                                               dayKeys: repo.chargeBaselines?.hrvHistory.dayKeys ?? [],
                                               hasRecovery: row?.recovery != nil)
            : nil
        let prior = TodayView.lastScoredRecoveryDay(days: repo.days, selectedDayKey: key, isToday: isToday,
                                                    todayScored: row?.recovery != nil,
                                                    isCalibrating: calibration != nil)
        d.charge = .resolve(todayRecovery: row?.recovery, priorScored: prior, calibrationNights: calibration, todayKey: key)
        let dayBefore = Repository.localDayKey(cal.date(byAdding: .day, value: -1, to: logical) ?? logical)
        d.previousCharge = repo.days.last(where: { $0.day == dayBefore })?.recovery

        // The day's window: from falling asleep when that mode is on, else from midnight.
        let start = cal.startOfDay(for: logical)
        let next = cal.date(byAdding: .day, value: 1, to: start) ?? start
        d.midnight = Int(start.timeIntervalSince1970)
        let calendarTo = isToday ? Int(Date().timeIntervalSince1970) : Int(next.timeIntervalSince1970)
        let markers = mode == .sleepOnset
            ? await repo.exploreSeries(key: DayCycleIntelligenceIntegration.onsetKey, source: "my-whoop") : []
        let from = markers.last(where: { $0.day == key }).map { Int($0.value) } ?? d.midnight
        let toExclusive = markers.last(where: { $0.day == Repository.localDayKey(next) }).map { Int($0.value) } ?? calendarTo
        let to = max(from, toExclusive - 1)

        // Effort: today's running score, never below what the stored row already earned.
        var live: Double?
        if isToday {
            let hr = await repo.hrSamples(from: from, to: to, limit: 200_000)
            let maxHR = profile.effortHRmax
            let resting = row?.restingHr.map(Double.init) ?? StrainScorer.defaultRestingHR
            let method = PuffinExperiment.effortMethod
            let sex = profile.sex
            live = await Task.detached(priority: .utility) {
                StrainScorer.strain(hr, maxHR: maxHR, restingHR: resting, method: method, sex: sex)
            }.value
        }
        d.effort = StrainScorer.effectiveEffort(live: live, stored: row?.strain)

        async let restA = repo.exploreSeries(key: "sleep_performance", source: "my-whoop")
        let midnight = d.midnight
        async let bucketsA = repo.hrBuckets(from: midnight, to: calendarTo, bucketSeconds: 300)
        async let workoutsA = repo.workoutRows()
        async let overCountA = repo.exploreSeries(key: "hrv_rr_overcount", source: "my-whoop", days: 14)

        let rest = await restA
        d.rest = TodayView.freshRestScore(todayValue: rest.last(where: { $0.day == key })?.value,
                                          lastDay: rest.last?.day, lastValue: rest.last?.value,
                                          isTodaySelected: isToday, todayKey: key)
        d.bars = DialLogic.heartBars(await bucketsA)
        let allWorkouts = await workoutsA
        d.workouts = allWorkouts.filter { $0.startTs >= from && $0.startTs < to }
        d.recentWorkouts = allWorkouts

        var spo2: [String: Double] = [:]
        if PuffinExperiment.spo2CandidateDisplayEnabled {
            let pts = await repo.exploreSeries(key: "spo2_candidate", source: "my-whoop", days: 14)
            spo2 = Dictionary(pts.map { ($0.day, $0.value) }, uniquingKeysWith: { a, _ in a })
        }
        spo2 = spo2.filter { $0.key <= key }
        let overCount = await overCountA
        d.vitals = BodyVitalSigns.readings(
            sourceRows: DialLogic.vitalRows(repo.vitalMetricRows, through: key),
            temperatureUnit: Self.temperatureUnit,
            now: isToday ? Date() : start.addingTimeInterval(12 * 3600),
            spo2CandidateByDay: spo2,
            hrvOverCountByDay: Dictionary(overCount.map { ($0.day, $0.value) }, uniquingKeysWith: { a, _ in a }),
            skinTempPreferred: SkinTempDisplay.Kind(rawValue: UserDefaults.standard.string(forKey: UnitPrefs.skinTempDisplayKey) ?? "") ?? .absolute)

        // The night that ended on this day, merged exactly as the Sleep screen merges it.
        let sessions = await repo.allSleepSessions()
        let midsleep = await repo.habitualMidsleepSec()
        let groups = SleepModel.navDays(navSessions: sessions.isEmpty ? repo.sleeps : sessions)
        if let group = groups.first(where: { g in
            g.first.map { Repository.localDayKey(Date(timeIntervalSince1970: TimeInterval($0.endTs))) == key } ?? false
        }) {
            d.night = SleepModel.mergeDay(group, habitualMidsleepSec: midsleep, motionByStart: [:])
        }

        // A slower, older request must not overwrite a newer day.
        guard mine == generation else { return }
        day = d
        loaded = true
        if d.isToday { Self.latestToday = d }
    }

    static var temperatureUnit: TemperatureUnit {
        let defaults = UserDefaults.standard
        let system = UnitSystem(rawValue: defaults.string(forKey: UnitPrefs.systemKey) ?? "") ?? .metric
        return UnitPrefs.resolveTemperature(system: system, override: defaults.string(forKey: UnitPrefs.temperatureKey) ?? "")
    }

    static func maxOffset(repo: Repository) -> Int {
        LiquidTodayView.maxDayOffset(earliestDayKey: repo.freshness.earliestDay,
                                     todayKey: Repository.logicalDayKey(Date()))
    }
}

// MARK: - Vitals, in words

extension BodyVitalReading {
    var isOff: Bool { banding.band == .outOfRange && key != "spo2raw" }

    /// One short word for a list: where this sits against your own nights.
    var dialWord: String {
        switch banding.band {
        case .noData:     return String(localized: "No reading")
        case .inRange:    return banding.basis == .personal ? String(localized: "Usual") : String(localized: "Typical")
        case .outOfRange:
            guard let value, let up = DialLogic.isAboveUsual(value: value, recent: sparkline ?? []) else { return String(localized: "Off") }
            if key == "skin" { return up ? String(localized: "Warm") : String(localized: "Cool") }
            return up ? String(localized: "High") : String(localized: "Low")
        }
    }

    /// The sentence the Body card leads with when this is the one that is off.
    var dialSentence: String {
        let name = dialName
        guard let value, let up = DialLogic.isAboveUsual(value: value, recent: sparkline ?? []) else {
            return String(localized: "\(name) is outside your range")
        }
        if key == "skin" { return up ? String(localized: "Skin is warmer than usual") : String(localized: "Skin is cooler than usual") }
        return up ? String(localized: "\(name) is higher than usual") : String(localized: "\(name) is lower than usual")
    }

    var dialName: String {
        switch key {
        case "resp": return String(localized: "Breathing")
        case "spo2": return String(localized: "Oxygen")
        case "rhr":  return String(localized: "Resting")
        case "hrv":  return String(localized: "HRV")
        case "skin": return String(localized: "Skin")
        default:     return label
        }
    }

    var dialIcon: String {
        switch key {
        case "resp": return "lungs"
        case "spo2": return "drop"
        case "rhr":  return "heart"
        case "hrv":  return "waveform.path.ecg"
        default:     return "thermometer.medium"
        }
    }

    /// The catalog key of this vital's own detail page.
    var dialMetricKey: String {
        switch key {
        case "resp": return "resp_rate"
        case "skin": return "skin_temp"
        default:     return key
        }
    }
}
#endif
