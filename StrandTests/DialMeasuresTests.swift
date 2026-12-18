import XCTest
import StrandAnalytics
import WhoopStore
@testable import Strand

/// Today's metrics: which there are, whose number each one is, and how it is printed.
@MainActor
final class DialMeasuresTests: XCTestCase {

    // MARK: The list

    /// The one that matters: a metric added to the catalog has to be put on Today, or this names it.
    func testEveryMetricNOOPKeepsIsOnToday() {
        let shown = Set(DialMeasures.all.flatMap(\.stored)).union(DialMeasures.headline)
        XCTAssertEqual(MetricCatalog.all.map(\.id).filter { !shown.contains($0) }, [])
        XCTAssertEqual(shown.subtracting(MetricCatalog.all.map(\.id)), [], "not in the catalog")
        XCTAssertEqual(Set(DialMeasures.all.map(\.key)).count, DialMeasures.all.count)
        for card in DialMeasure.Card.allCases { XCTAssertTrue(DialMeasures.all.contains { $0.card == card }) }
    }

    // MARK: Whose number

    private func figures(_ own: [String: Double] = [:], _ series: [String: [(day: String, value: Double)]] = [:], apple: [AppleDaily] = []) -> [DialFigure] {
        DialMeasures.figures(day: "2026-12-18", own: own, series: series, apple: apple)
    }

    func testTheDaysOwnRecordsComeFirstThenTheStoredOnesInOrder() {
        let series: [String: [(day: String, value: Double)]] = [
            "my-whoop:steps_est": [("2026-12-18", 4_000)], "apple-health:steps": [("2026-12-18", 9_000)],
        ]
        XCTAssertEqual(figures([:], series).first?.value, 9_000)
        XCTAssertEqual(figures([:], series).first?.page, "apple-health:steps")
        XCTAssertEqual(figures(["steps": 12_000], series).first?.value, 12_000)
        // A number worked out from the day has a page only where a history is kept.
        let asleep = figures(["sleep_total_min": 400]).first
        XCTAssertEqual(asleep?.value, 400)
        XCTAssertNil(asleep?.page)
        XCTAssertEqual(figures(["sleep_total_min": 400], ["my-whoop:sleep_total_min": [("2026-11-02", 390)]]).first?.page, "my-whoop:sleep_total_min")
    }

    func testAYesterdayStandsOnlyForWhatIsNotMeasuredDaily() {
        let old: [(day: String, value: Double)] = [("2026-12-12", 51), ("2026-12-20", 99)]
        let got = figures([:], ["my-whoop:vo2max_est": old, "apple-health:weight": old, "my-whoop:resp_rate": old, "noop-mood:mood": old])
        XCTAssertEqual(got.map(\.id), ["vo2max_est", "weight"])
        XCTAssertEqual(got.map(\.value), [51, 51], "and never a later day's")
        XCTAssertTrue(figures([:], ["my-whoop:vo2max_est": [("2026-10-01", 51)]]).isEmpty, "a figure from months ago is not this day's")
    }

    func testAnAppleDayFillsInWhatItsSeriesLacks() {
        let day = AppleDaily(day: "2026-12-18", steps: 8_200, activeKcal: 510, basalKcal: nil, vo2max: nil, avgHr: nil, maxHr: nil, walkingHr: nil, weightKg: 74)
        let got = figures(apple: [day])
        XCTAssertEqual(got.map(\.id), ["steps", "energy_kcal", "weight"])
        XCTAssertEqual(got.compactMap(\.page), [], "no history to open")
    }

    func testTheShareSitsBesideTheTime() {
        let got = figures(["restorative_min": 185, "restorative_pct": 45.4])
        XCTAssertEqual(got.map(\.id), ["restorative_min"])
        XCTAssertEqual(got.first?.note, "45%")
    }

    func testOnlyWhatHasNeverHadAValueIsNamed() {
        let series: [String: [(day: String, value: Double)]] = ["my-whoop:vitality": [("2026-11-01", 60)]]
        let names = DialMeasures.missing(figures(["steps": 1]), shown: ["hrv"], series: series)
        XCTAssertFalse(names.contains("Steps"))
        XCTAssertFalse(names.contains("HRV"))
        XCTAssertFalse(names.contains("Vitality"), "it has a history, just not today")
        XCTAssertFalse(names.contains("Strength"), "a day without a lift is not a gap")
        XCTAssertFalse(names.contains("Band score"), "no other band is expected")
        XCTAssertTrue(names.contains("Weight"))
        XCTAssertTrue(names.contains("Mood"))
    }

    // MARK: The day's own records

    private func day(_ key: String, asleep: Double = 420, rhr: Int? = 55, hrv: Double? = 70) -> DailyMetric {
        DailyMetric(day: key, totalSleepMin: asleep, efficiency: 91, deepMin: 80, remMin: 100, lightMin: asleep - 180, disturbances: 6,
                    restingHr: rhr, avgHrv: hrv, recovery: 60, strain: 40, exerciseCount: 1)
    }

    func testANightIsReadTheWayTheSleepTabReadsIt() throws {
        let row = day("2026-12-18")
        var r = DialMeasures.Records(key: "2026-12-18", row: row)
        r.days = [day("2026-12-16"), day("2026-12-17"), row]
        r.night = Night(session: CachedSleepSession(startTs: 0, endTs: 27_600, efficiency: 91, restingHr: 55, avgHrv: 70, stagesJSON: nil),
                        stages: Stages(awake: 40, light: 240, deep: 80, rem: 100))
        r.imported = ["2026-12-18": ImportedSleepFigures(performancePct: nil, consistencyPct: 69, needMin: 480, debtMin: nil)]
        let own = DialMeasures.own(r)
        XCTAssertEqual(own["sleep_total_min"], 420)
        XCTAssertEqual(own["in_bed_min"], 460)
        XCTAssertEqual(own["sleep_efficiency"], 91)
        XCTAssertEqual(own["restorative_min"], 180)
        XCTAssertEqual(try XCTUnwrap(own["restorative_pct"]), 180.0 / 420 * 100, accuracy: 0.001)
        XCTAssertEqual(own["wakeups"], 6)
        XCTAssertEqual(own["sleep_need_min"], 480)
        XCTAssertEqual(try XCTUnwrap(own["hours_vs_needed_pct"]), 87.5, accuracy: 0.001)
        XCTAssertEqual(own["sleep_consistency"], 69)
        let ledger = SleepModel.debtLedger(days: r.days, napSleepMinByDay: [:])
        XCTAssertEqual(try XCTUnwrap(own["sleep_debt_min"]), ledger.isDebt ? ledger.magnitudeMin : 0, accuracy: 0.001)
        // Without a night none of it is made up.
        r.night = nil
        XCTAssertNil(DialMeasures.own(r)["sleep_need_min"])
        XCTAssertNil(DialMeasures.own(r)["wakeups"])
    }

    func testHeartZonesAndLifts() {
        var r = DialMeasures.Records(key: "2026-12-18")
        r.buckets = [HRBucket(ts: 0, bpm: 50, minBpm: 44, maxBpm: 58), HRBucket(ts: 300, bpm: 90, minBpm: 61, maxBpm: 164)]
        r.zones = [5, 10, 15, 8, 2]
        r.workouts = [WorkoutRow(startTs: 0, endTs: 2_700, sport: "Strength", source: "my-whoop", durationS: nil, energyKcal: nil, avgHr: nil, maxHr: nil,
                                 strain: nil, distanceM: nil, zonesJSON: nil, notes: nil, steps: nil)]
        let own = DialMeasures.own(r)
        XCTAssertEqual([own["min_hr"], own["avg_hr"], own["max_hr"]], [44, 70, 164])
        XCTAssertEqual([own["hr_zones13_min"], own["hr_zones45_min"], own["hr_zones_all_min"]], [30, 10, 40])
        XCTAssertEqual(own["strength_min"], 45)
        XCTAssertNil(DialMeasures.own(.init(key: "2026-12-18"))["hr_zones_all_min"])
    }

    func testAnOlderDayIsNotGivenAnotherDaysStress() {
        var r = DialMeasures.Records(key: "2026-12-18", isToday: false, row: day("2026-12-18", rhr: nil, hrv: nil))
        r.days = (10...17).map { day("2026-12-\($0)", rhr: 50 + $0 % 4, hrv: Double(60 + $0 % 5)) } + [day("2026-12-18", rhr: nil, hrv: nil)]
        XCTAssertNil(DialMeasures.own(r)["stress"])
        r.isToday = true
        XCTAssertNotNil(DialMeasures.own(r)["stress"], "before the first sync of the day, last night's still stands")
    }

    // MARK: Print

    func testHowEachKindOfNumberIsPrinted() throws {
        func text(_ key: String, _ v: Double, _ system: UnitSystem = .metric, note: String? = nil) throws -> String {
            let m = try XCTUnwrap(DialMeasures.all.first { $0.key == key })
            let t = DialMeasures.text(DialFigure(measure: m, value: v, page: nil, note: note), system: system, temperature: system == .imperial ? .fahrenheit : .celsius)
            return t.unit.isEmpty ? t.value : t.value + "|" + t.unit
        }
        XCTAssertEqual(try text("sleep_deep_min", 84), "1 h 24 m")
        XCTAssertEqual(try text("restorative_min", 185, note: "45%"), "3 h 5 m|45%")
        XCTAssertEqual(try text("sleep_efficiency", 97.6), "98|%")
        XCTAssertEqual(try text("weight", 74), "74.0|kg")
        XCTAssertEqual(try text("weight", 74, .imperial), "163.1|lb")
        XCTAssertEqual(try text("vo2max_est", 52.4), "52")
        XCTAssertEqual(try text("body_fat", 16.5), "16.5|%")
        XCTAssertEqual(try text("stress", 1.82), "1.8|/3")
        XCTAssertEqual(try text("mood", 4), "4|/5")
        XCTAssertEqual(try text("protein_g", 141), "141|g")
        XCTAssertEqual(try text("water", 1.2, note: "of 2.6 L"), "1.2|of 2.6 L")
        XCTAssertEqual(try text("min_hr", 44), "44|bpm")
        XCTAssertEqual(try text("steps", 640), "640")
        XCTAssertTrue(try text("steps", 14_660).hasPrefix("14"))
        // A move from the baseline scales; it does not gain 32 degrees.
        XCTAssertEqual(try text("skin_temp", -0.1), "-0.1|Δ°C")
        XCTAssertEqual(try text("skin_temp", 1, .imperial), "+1.8|Δ°F")
    }

    func testDaysBefore() {
        XCTAssertEqual(DialMeasures.day("2026-12-18", minus: 0), "2026-12-18")
        XCTAssertEqual(DialMeasures.day("2026-12-18", minus: 30), "2026-11-18")
        XCTAssertEqual(DialMeasures.day("2026-03-01", minus: 1), "2026-02-28")
        XCTAssertEqual(DialMeasures.day("nonsense", minus: 3), "nonsense")
    }
}

/// The settings pages: every one has its settings, and the search finds them.
final class DialSettingsTests: XCTestCase {

    func testEveryPageHasSettingsAndEverySettingHasAName() {
        for page in DialSettingsPage.allCases {
            XCTAssertFalse(page.title.isEmpty)
            XCTAssertTrue(DialSetting.allCases.contains { $0.page == page }, "\(page) is empty")
        }
        for s in DialSetting.allCases {
            XCTAssertFalse(s.title.isEmpty)
            let words = s.title + (s.note ?? "")
            XCTAssertNil(words.rangeOfCharacter(from: CharacterSet(charactersIn: "\u{2013}\u{2014}")), "a dash in \(s)")
        }
    }

    func testSearch() {
        func first(_ text: String) -> DialSettingsPage.Hit? { DialSettingsPage.find(text).first }
        XCTAssertEqual(first("alarm"), .init(page: .alarms, setting: nil))
        XCTAssertEqual(first("dark"), .init(page: .look, setting: nil))
        XCTAssertEqual(first("wrist alerts")?.setting, .wrist)
        XCTAssertEqual(first("overnight")?.setting, .hrvnight)
        XCTAssertTrue(DialSettingsPage.find("Wake").contains(.init(page: .alarms, setting: .alarm)))
        XCTAssertTrue(DialSettingsPage.find("water").contains(.init(page: .trackers, setting: .hydration)))
        XCTAssertEqual(DialSettingsPage.find("  "), [])
        XCTAssertEqual(DialSettingsPage.find("zzzz"), [])
        XCTAssertLessThanOrEqual(DialSettingsPage.find("a").count, 14)
    }

    func testWhatThisStrapHasNoUseForIsNotFound() {
        XCTAssertTrue(DialSettingsPage.find("oura").contains { $0.setting == .ouraday })
        XCTAssertFalse(DialSettingsPage.find("oura", without: [.ouraday]).contains { $0.setting == .ouraday })
    }

    func testAnExplanationOpensWithItsFirstSentence() {
        let long = "Keeps the strap quiet. " + String(repeating: "More about it. ", count: 4)
        XCTAssertEqual(DialLogic.opening(long).first, "Keeps the strap quiet. More about it.", "a first sentence under 28 letters takes the next one too")
        XCTAssertEqual(DialLogic.opening(long).first + DialLogic.opening(long).rest, long)
        XCTAssertEqual(DialLogic.opening("One sentence, and nothing to hide after it.").rest, "")
        XCTAssertEqual(DialLogic.opening("The master switch for every wrist buzz. Off is off.").rest, "", "a tail of a few words is shown")
        XCTAssertEqual(DialLogic.opening("").first, "")
        XCTAssertEqual(DialLogic.opening("Goes up to 1.5 times, then stops there for good and all.").rest, "", "a decimal point ends nothing")
    }
}
