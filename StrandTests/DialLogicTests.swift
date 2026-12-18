import XCTest
import StrandAnalytics
import WhoopStore
@testable import Strand

/// The dial design's decisions: which verdict shows, how many fins stand, where today's target sits.
@MainActor
final class DialLogicTests: XCTestCase {

    // MARK: Verdicts

    func testNoChargeNeverGivesAdvice() {
        for level in [ReadinessEngine.Level.primed, .balanced, .strained, .rundown, .insufficient] {
            XCTAssertEqual(DialLogic.verdict(level: level, charge: nil), .learning)
        }
    }

    func testGoHardNeedsBothAHighChargeAndPrimedReadiness() {
        XCTAssertEqual(DialLogic.verdict(level: .primed, charge: 67), .push)
        XCTAssertEqual(DialLogic.verdict(level: .primed, charge: 66), .steady)
        XCTAssertEqual(DialLogic.verdict(level: .balanced, charge: 99), .steady)
        XCTAssertEqual(DialLogic.verdict(level: .insufficient, charge: 99), .steady)
    }

    func testALowChargeNeverReadsAsFineToTrain() {
        XCTAssertEqual(DialLogic.verdict(level: .balanced, charge: 33), .easy)
        XCTAssertEqual(DialLogic.verdict(level: .insufficient, charge: 10), .easy)
    }

    func testRunDownAlwaysRestsWhateverTheCharge() {
        for charge in [5.0, 50, 95] { XCTAssertEqual(DialLogic.verdict(level: .rundown, charge: charge), .rest) }
        XCTAssertEqual(DialLogic.verdict(level: .strained, charge: 95), .easy)
    }

    // MARK: Comparison

    func testAnOlderDayIsDescribedNotAdvised() {
        XCTAssertEqual(DialLogic.pastTitle(charge: 67), "Well charged")
        XCTAssertEqual(DialLogic.pastTitle(charge: 66.9), "Half charged")
        XCTAssertEqual(DialLogic.pastTitle(charge: 33.9), "Low on charge")
        XCTAssertEqual(DialLogic.pastTitle(charge: nil), "No score")
        XCTAssertEqual(DialLogic.comparison(today: 58, yesterday: 43, isToday: false), "15 better than the day before")
        XCTAssertEqual(DialLogic.comparison(today: 36, yesterday: 50, isToday: false), "14 lower than the day before")
        XCTAssertEqual(DialLogic.comparison(today: 50, yesterday: 50, isToday: false), "Same as the day before")
    }

    func testComparisonUsesTheRoundedNumbersOnScreen() {
        // 71.6 shows as 72 and 63.4 as 63, so the words must say 9, not 8.
        XCTAssertEqual(DialLogic.comparison(today: 71.6, yesterday: 63.4), "9 better than yesterday")
        XCTAssertEqual(DialLogic.comparison(today: 60, yesterday: 64), "4 lower than yesterday")
        XCTAssertEqual(DialLogic.comparison(today: 60.4, yesterday: 59.6), "Same as yesterday")
        XCTAssertNil(DialLogic.comparison(today: nil, yesterday: 60))
        XCTAssertNil(DialLogic.comparison(today: 60, yesterday: nil))
    }

    // MARK: Effort target

    func testTargetIsTheCoupledBandOnTheHundredScale() throws {
        for charge in [10.0, 50, 90] {
            let band = try XCTUnwrap(CoupledView.optimalStrainRange(recovery: charge))
            let target = try XCTUnwrap(DialLogic.effortTarget(charge: charge, level: .balanced))
            XCTAssertEqual(target.lowerBound, Double(band.lowerBound) / 21 * 100, accuracy: 0.001)
            XCTAssertEqual(target.upperBound, Double(band.upperBound) / 21 * 100, accuracy: 0.001)
            XCTAssertLessThanOrEqual(target.upperBound, 100)
        }
        XCTAssertNil(DialLogic.effortTarget(charge: nil, level: .balanced))
    }

    func testTheTargetNeverAsksForMoreThanTheWordsAdvise() throws {
        let low = try XCTUnwrap(CoupledView.optimalStrainRange(recovery: 20))
        let ceiling = Double(low.upperBound) / 21 * 100
        for charge in [20.0, 50, 90] {
            let easy = try XCTUnwrap(DialLogic.effortTarget(charge: charge, level: .strained))
            XCTAssertEqual(easy.lowerBound, Double(low.lowerBound) / 21 * 100, accuracy: 0.001)
            XCTAssertEqual(easy.upperBound, ceiling, accuracy: 0.001)
            let rest = try XCTUnwrap(DialLogic.effortTarget(charge: charge, level: .rundown))
            XCTAssertEqual(rest.lowerBound, 0)
            XCTAssertEqual(rest.upperBound, ceiling, accuracy: 0.001)
            XCTAssertEqual(DialLogic.effortState(0, target: rest), .inside)
        }
    }

    func testEffortStateAtTheEdgesOfTheBand() {
        XCTAssertEqual(DialLogic.effortState(40, target: 48...67), .below(8))
        XCTAssertEqual(DialLogic.effortState(48, target: 48...67), .inside)
        XCTAssertEqual(DialLogic.effortState(67, target: 48...67), .inside)
        XCTAssertEqual(DialLogic.effortState(67.1, target: 48...67), .above)
    }

    // MARK: The dial

    func testFinsMatchTheNumberInTheMiddle() {
        XCTAssertEqual(DialLogic.litFins(nil), 0)
        XCTAssertEqual(DialLogic.litFins(.nan), 0)
        XCTAssertEqual(DialLogic.litFins(0.2), 1)
        XCTAssertEqual(DialLogic.litFins(71.6), 72)
        XCTAssertEqual(DialLogic.litFins(100), 100)
        XCTAssertEqual(DialLogic.litFins(140), 100)
    }

    func testStandingFinsClimbAndTheRestLieFlat() {
        let heights = (0..<DialLogic.finCount).map { DialLogic.finHeight($0, lit: 72) }
        for i in 1..<72 { XCTAssertGreaterThanOrEqual(heights[i], heights[i - 1]) }
        XCTAssertEqual(heights.max(), heights[71])
        XCTAssertTrue(heights[72...].allSatisfy { $0 == DialLogic.lowFin })
        XCTAssertGreaterThan(DialLogic.finHeight(0, lit: 1), DialLogic.lowFin)
    }

    func testFinsRiseInOrderInsideTheSweep() {
        for lit in [1, 2, 50, 100] {
            let starts = (0..<lit).map { DialLogic.riseStart($0, lit: lit) }
            XCTAssertEqual(starts, starts.sorted())
            XCTAssertGreaterThanOrEqual(starts.first ?? 0, 0)
            XCTAssertLessThan(starts.last ?? 0, 1)
        }
    }

    // MARK: Heart rate strip

    func testHeartBarsKeepTheTrueExtremesAndTheGaps() {
        let buckets = [
            HRBucket(ts: 0, bpm: 60, minBpm: 52, maxBpm: 70),
            HRBucket(ts: 300, bpm: 90, minBpm: 61, maxBpm: 141),
            HRBucket(ts: 3_000, bpm: 70, minBpm: 66, maxBpm: 74),
        ]
        XCTAssertEqual(DialLogic.heartBars(buckets), [
            .init(startTs: 0, low: 52, high: 141),
            .init(startTs: 3_000, low: 66, high: 74),
        ])
        XCTAssertEqual(DialLogic.heartBars([]), [])
    }

    // MARK: Vitals and text

    func testAnOlderDayShowsItsOwnVitals() throws {
        let days = (1...20).map { i in
            DailyMetric(day: String(format: "2026-12-%02d", i), totalSleepMin: 430, efficiency: 90, deepMin: 80,
                        remMin: 100, lightMin: 250, disturbances: 4, restingHr: 50 + i, avgHrv: Double(60 + i),
                        recovery: 60, strain: 40, exerciseCount: 0, spo2Pct: 97, skinTempDevC: 0, respRateBpm: 14)
        }
        let rows = days.map { SourcedDailyMetric(metric: $0, source: .localCache) }
        let noon = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 12)))
        let read = BodyVitalSigns.readings(sourceRows: DialLogic.vitalRows(rows, through: "2026-12-12"),
                                           temperatureUnit: .celsius, now: noon)
        let hrv = try XCTUnwrap(read.first { $0.key == "hrv" })
        XCTAssertEqual(hrv.value, 72)
        XCTAssertEqual(hrv.day, "2026-12-12")
        XCTAssertEqual(hrv.sparkline?.last, 72)
        XCTAssertEqual(read.first { $0.key == "rhr" }?.value, 62)
    }

    func testDirectionNeedsEnoughNightsToCompareWith() {
        XCTAssertNil(DialLogic.isAboveUsual(value: 60, recent: [50, 50, 60]))
        XCTAssertEqual(DialLogic.isAboveUsual(value: 60, recent: [50, 50, 50, 60]), true)
        XCTAssertEqual(DialLogic.isAboveUsual(value: 40, recent: [50, 50, 50, 40]), false)
    }

    func testDurations() {
        XCTAssertEqual(DialLogic.duration(minutes: 444), "7 h 24 m")
        XCTAssertEqual(DialLogic.duration(minutes: 480), "8 h")
        XCTAssertEqual(DialLogic.duration(minutes: 42), "42 m")
        XCTAssertNil(DialLogic.duration(minutes: nil))
    }

    func testTheMacNeverSwitchesDesign() { XCTAssertFalse(DialDesign.isOn) }
}
