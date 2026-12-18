import Foundation
import StrandAnalytics
import WhoopStore

// MARK: - Dial design: the decisions behind the screens
//
// Everything the dial screens DECIDE (which verdict to show, how many fins stand, where today's target
// sits) lives here, away from SwiftUI, so it can be tested without a phone. Nothing in this file scores
// anything: every input is a number the existing engines already produced, and nothing is written back.

/// The switch between this design and the one NOOP ships with. iPhone only: the Mac keeps its sidebar.
enum DialDesign {
    static let key = "noop.dialDesign"
    static var isOn: Bool {
        #if os(iOS)
        return UserDefaults.standard.object(forKey: key) as? Bool ?? true
        #else
        return false
        #endif
    }
}

enum DialLogic {

    // MARK: Verdicts

    /// What the Today stage says. One of five, so the words, the colour and the button can never disagree.
    enum Verdict: Equatable { case push, steady, easy, rest, learning }

    /// Readiness decides, Charge holds a veto in both directions: "Go hard" never sits over a low Charge,
    /// and a thin baseline never claims more than the score itself supports.
    static func verdict(level: ReadinessEngine.Level, charge: Double?) -> Verdict {
        guard let charge else { return .learning }
        switch level {
        case .primed:       return charge >= 67 ? .push : .steady
        case .balanced:     return charge < 34 ? .easy : .steady
        case .strained:     return .easy
        case .rundown:      return .rest
        case .insufficient: return charge < 34 ? .easy : .steady
        }
    }

    static func title(_ verdict: Verdict) -> String {
        switch verdict {
        case .push:     return String(localized: "Go hard today")
        case .steady:   return String(localized: "Train as you feel")
        case .easy:     return String(localized: "Keep it easy")
        case .rest:     return String(localized: "Rest today")
        case .learning: return String(localized: "Getting to know you")
        }
    }

    /// What the Today stage says about a day that is over: how charged it was, never advice for it.
    static func pastTitle(charge: Double?) -> String {
        guard let charge else { return String(localized: "No score") }
        switch charge {
        case 67...:   return String(localized: "Well charged")
        case 34..<67: return String(localized: "Half charged")
        default:      return String(localized: "Low on charge")
        }
    }

    /// The Sleep stage's words for a Rest score.
    static func restTitle(_ score: Double?) -> String {
        guard let score else { return String(localized: "No night yet") }
        switch score {
        case 85...:   return String(localized: "Slept well")
        case 70..<85: return String(localized: "A solid night")
        case 50..<70: return String(localized: "A fair night")
        default:      return String(localized: "A rough night")
        }
    }

    /// "9 better than yesterday". Nil when either day is missing, so nothing is compared with a guess.
    /// The day before an older day is not yesterday, so the words change with it.
    static func comparison(today: Double?, yesterday: Double?, isToday: Bool = true) -> String? {
        guard let today, let yesterday else { return nil }
        let d = Int(today.rounded()) - Int(yesterday.rounded())
        guard isToday else {
            if d == 0 { return String(localized: "Same as the day before") }
            return d > 0 ? String(localized: "\(d) better than the day before")
                         : String(localized: "\(-d) lower than the day before")
        }
        if d == 0 { return String(localized: "Same as yesterday") }
        return d > 0 ? String(localized: "\(d) better than yesterday")
                     : String(localized: "\(-d) lower than yesterday")
    }

    // MARK: Effort target

    /// Today's Effort band on the 0 to 100 axis, from the SAME approved Charge mapping the Coupled view
    /// shows (`CoupledView.optimalStrainRange`, a 0 to 21 band). One mapping, two axes.
    ///
    /// On a day the verdict calls easy it is the lowest band whatever the Charge, and on a rest day only that
    /// band's ceiling, so the target never asks for what the words advise against.
    @MainActor static func effortTarget(charge: Double?, level: ReadinessEngine.Level) -> ClosedRange<Double>? {
        let says = verdict(level: level, charge: charge)
        let gentle = says == .easy || says == .rest
        guard let band = CoupledView.optimalStrainRange(recovery: gentle ? charge.map { min($0, 33) } : charge) else { return nil }
        return (says == .rest ? 0 : Double(band.lowerBound) / 21 * 100)...(Double(band.upperBound) / 21 * 100)
    }

    enum EffortState: Equatable { case below(Double), inside, above }

    static func effortState(_ effort: Double, target: ClosedRange<Double>) -> EffortState {
        if effort < target.lowerBound { return .below(target.lowerBound - effort) }
        return effort > target.upperBound ? .above : .inside
    }

    // MARK: The dial

    static let finCount = 100
    static let lowFin = 0.075

    /// How many of the hundred fins stand for a 0 to 100 score. A real score never draws an empty dial.
    static func litFins(_ score: Double?) -> Int {
        guard let score, score.isFinite else { return 0 }
        return min(finCount, max(1, Int(score.rounded())))
    }

    /// Height of a standing fin: a rising sweep, with the last one taller so the eye lands on the score.
    static func finHeight(_ index: Int, lit: Int) -> Double {
        guard index >= 0, index < lit else { return lowFin }
        let k = lit > 1 ? Double(index) / Double(lit - 1) : 1
        return 0.26 + 0.46 * pow(k, 1.5) + (index == lit - 1 ? 0.16 : 0)
    }

    /// When fin `index` starts to rise, as a fraction of the whole sweep. Eases out, like a hand slowing.
    static func riseStart(_ index: Int, lit: Int) -> Double {
        guard lit > 0 else { return 0 }
        let reach = min(1, max(0, Double(index) / Double(lit + 8)))
        return 1 - pow(1 - reach, 1 / 2.2)
    }

    // MARK: Heart rate strip

    struct HeartBar: Equatable {
        let startTs: Int
        let low: Double
        let high: Double
    }

    /// Folds the stored 5 minute buckets into wider bars that keep the true lowest and highest beat.
    /// An hour with no readings stays a gap.
    static func heartBars(_ buckets: [HRBucket], binSeconds: Int = 600) -> [HeartBar] {
        guard binSeconds > 0 else { return [] }
        var bins: [Int: (lo: Double, hi: Double)] = [:]
        for b in buckets where b.maxBpm > 0 {
            let key = b.ts / binSeconds * binSeconds
            let old = bins[key]
            bins[key] = (min(old?.lo ?? b.minBpm, b.minBpm), max(old?.hi ?? b.maxBpm, b.maxBpm))
        }
        return bins.keys.sorted().compactMap { k in
            bins[k].map { HeartBar(startTs: k, low: $0.lo, high: $0.hi) }
        }
    }

    // MARK: Vitals

    /// The nights a day could know about: its own and the ones before it. Without this an older day shows
    /// the newest night's vitals under its own name.
    static func vitalRows(_ rows: [SourcedDailyMetric], through day: String) -> [SourcedDailyMetric] {
        rows.filter { $0.metric.day <= day }
    }

    /// Which way an off-range vital is off, read against its own recent nights. Nil when there is
    /// nothing to compare with, so the caller says "outside your range" instead of guessing.
    static func isAboveUsual(value: Double, recent: [Double]) -> Bool? {
        let past = recent.dropLast()
        guard past.count >= 3 else { return nil }
        let mean = past.reduce(0, +) / Double(past.count)
        return value == mean ? nil : value > mean
    }

    // MARK: Text

    /// An explanation as its opening sentence and the rest. A first word like "Optional." is not worth a
    /// line of its own, and neither is a tail of a few words worth hiding.
    static func opening(_ text: String) -> (first: String, rest: String) {
        let c = Array(text)
        var cut = 0
        for i in c.indices where ".!?".contains(c[i]) && (i + 1 == c.count || c[i + 1].isWhitespace) {
            cut = i + 1
            if cut >= 28 { break }
        }
        guard cut > 0, c.count - cut >= 24 else { return (text, "") }
        return (String(c[..<cut]), String(c[cut...]))
    }

    /// "7 h 24 m"
    static func duration(minutes: Double?) -> String? {
        guard let minutes, minutes.isFinite, minutes >= 0 else { return nil }
        let total = Int(minutes.rounded())
        let h = total / 60, m = total % 60
        if h == 0 { return String(localized: "\(m) m") }
        return m == 0 ? String(localized: "\(h) h") : String(localized: "\(h) h \(m) m")
    }
}
