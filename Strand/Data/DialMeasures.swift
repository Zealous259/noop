import Foundation
import StrandAnalytics
import WhoopStore

// MARK: - Every metric, for Today
//
// Today shows every number NOOP keeps for a day, sorted into cards. This file says which card a metric sits
// on, where its value comes from and how it is printed; the cards only draw it. `DialMeasuresTests` holds
// the list against `MetricCatalog`, so a metric added to the app later cannot be missing from Today without
// a test failing.

/// One kind of number Today can show.
struct DialMeasure: Identifiable, Equatable {
    enum Card: String, CaseIterable { case heart, vitals, sleep, activity, fitness, body, food }

    let key: String
    let name: String
    let card: Card
    /// The catalog entries that hold it ("source:key"), best first. Empty when NOOP works the number out
    /// from the day itself and keeps no history of it.
    var stored: [String] = []
    /// How many days an older value still stands. Weekly figures and the scales are not measured daily.
    var carry = 0
    /// Only there on some days by nature (a lift, a session), so a day without it is not a gap in the data.
    var occasional = false

    var id: String { key }
}

/// A measure with its value on one day.
struct DialFigure: Identifiable, Equatable {
    let measure: DialMeasure
    let value: Double
    /// The catalog entry whose page shows its history. Nil when that page would be empty.
    var page: String?
    /// Printed beside the number in place of a unit: a share, or a goal.
    var note: String?

    var id: String { measure.key }
}

enum DialMeasures {

    /// In the order the cards print them.
    static let all: [DialMeasure] = [
        .init(key: "min_hr", name: String(localized: "Lowest"), card: .heart),
        .init(key: "avg_hr", name: String(localized: "Average"), card: .heart, stored: ["my-whoop:avg_hr", "xiaomi-band:avg_hr"]),
        .init(key: "max_hr", name: String(localized: "Highest"), card: .heart, stored: ["my-whoop:max_hr", "xiaomi-band:max_hr"]),

        .init(key: "hrv", name: String(localized: "HRV"), card: .vitals, stored: ["my-whoop:hrv"]),
        .init(key: "rhr", name: String(localized: "Resting"), card: .vitals, stored: ["my-whoop:rhr", "xiaomi-band:rhr"]),
        .init(key: "resp_rate", name: String(localized: "Breathing"), card: .vitals, stored: ["my-whoop:resp_rate"]),
        .init(key: "skin_temp", name: String(localized: "Skin"), card: .vitals, stored: ["my-whoop:skin_temp"]),
        .init(key: "spo2", name: String(localized: "Oxygen"), card: .vitals, stored: ["my-whoop:spo2", "xiaomi-band:spo2"]),
        .init(key: "stress", name: String(localized: "Stress"), card: .vitals, stored: ["my-whoop:stress"]),
        .init(key: "band_stress", name: String(localized: "Band stress"), card: .vitals, stored: ["xiaomi-band:stress"]),
        .init(key: "mood", name: String(localized: "Mood"), card: .vitals, stored: ["noop-mood:mood"]),

        .init(key: "sleep_total_min", name: String(localized: "Asleep"), card: .sleep, stored: ["my-whoop:sleep_total_min", "xiaomi-band:sleep_total_min"]),
        .init(key: "in_bed_min", name: String(localized: "In bed"), card: .sleep, stored: ["my-whoop:in_bed_min"]),
        .init(key: "sleep_efficiency", name: String(localized: "Efficiency"), card: .sleep, stored: ["my-whoop:sleep_efficiency"]),
        .init(key: "sleep_deep_min", name: String(localized: "Deep"), card: .sleep, stored: ["my-whoop:sleep_deep_min", "xiaomi-band:sleep_deep_min"]),
        .init(key: "sleep_rem_min", name: String(localized: "REM"), card: .sleep, stored: ["my-whoop:sleep_rem_min", "xiaomi-band:sleep_rem_min"]),
        .init(key: "sleep_light_min", name: String(localized: "Light"), card: .sleep, stored: ["my-whoop:sleep_light_min", "xiaomi-band:sleep_light_min"]),
        .init(key: "restorative_min", name: String(localized: "Restorative"), card: .sleep, stored: ["my-whoop:restorative_min"]),
        .init(key: "restorative_pct", name: String(localized: "Restorative"), card: .sleep, stored: ["my-whoop:restorative_pct"], occasional: true),
        .init(key: "wakeups", name: String(localized: "Wake-ups"), card: .sleep),
        .init(key: "sleep_need_min", name: String(localized: "Needed"), card: .sleep, stored: ["my-whoop:sleep_need_min"]),
        .init(key: "hours_vs_needed_pct", name: String(localized: "Of need"), card: .sleep, stored: ["my-whoop:hours_vs_needed_pct"]),
        .init(key: "sleep_debt_min", name: String(localized: "Owed"), card: .sleep, stored: ["my-whoop:sleep_debt_min"]),
        .init(key: "sleep_consistency", name: String(localized: "Consistency"), card: .sleep, stored: ["my-whoop:sleep_consistency"]),
        .init(key: "sleep_score", name: String(localized: "Band score"), card: .sleep, stored: ["xiaomi-band:sleep_score"]),

        .init(key: "steps", name: String(localized: "Steps"), card: .activity,
              stored: ["my-whoop:steps", "apple-health:steps", "xiaomi-band:steps", "my-whoop:steps_est"]),
        .init(key: "energy_kcal", name: String(localized: "Calories"), card: .activity,
              stored: ["apple-health:active_kcal", "my-whoop:energy_kcal", "xiaomi-band:energy_kcal"]),
        .init(key: "hr_zones13_min", name: String(localized: "Zones 1-3"), card: .activity, stored: ["my-whoop:hr_zones13_min"], occasional: true),
        .init(key: "hr_zones45_min", name: String(localized: "Zones 4-5"), card: .activity, stored: ["my-whoop:hr_zones45_min"], occasional: true),
        .init(key: "hr_zones_all_min", name: String(localized: "All zones"), card: .activity, stored: ["my-whoop:hr_zones_all_min"], occasional: true),
        .init(key: "strength_min", name: String(localized: "Strength"), card: .activity, stored: ["my-whoop:strength_min"], occasional: true),
        .init(key: "intensity_min", name: String(localized: "Intensity"), card: .activity, stored: ["xiaomi-band:intensity_min"], occasional: true),

        .init(key: "vo2max_est", name: String(localized: "VO₂ max"), card: .fitness, stored: ["my-whoop:vo2max_est"], carry: weekly),
        .init(key: "vo2max", name: String(localized: "VO₂ Apple"), card: .fitness, stored: ["apple-health:vo2max"], carry: weekly),
        .init(key: "vitality", name: String(localized: "Vitality"), card: .fitness, stored: ["my-whoop:vitality", "xiaomi-band:vitality"], carry: weekly),
        .init(key: "fitness_age", name: String(localized: "Fitness age"), card: .fitness, stored: ["my-whoop:fitness_age"], carry: weekly),
        .init(key: "body_age", name: String(localized: "Body age"), card: .fitness, stored: ["my-whoop:body_age"], carry: weekly),

        .init(key: "weight", name: String(localized: "Weight"), card: .body, stored: ["apple-health:weight"], carry: scales),
        .init(key: "body_fat", name: String(localized: "Body fat"), card: .body, stored: ["apple-health:body_fat"], carry: scales),
        .init(key: "lean_mass", name: String(localized: "Lean mass"), card: .body, stored: ["apple-health:lean_mass"], carry: scales),
        .init(key: "bmi", name: String(localized: "BMI"), card: .body, stored: ["apple-health:bmi"], carry: scales),

        .init(key: "calories_in", name: String(localized: "Eaten"), card: .food, stored: ["nutrition-csv:calories_in"]),
        .init(key: "protein_g", name: String(localized: "Protein"), card: .food, stored: ["nutrition-csv:protein_g"]),
        .init(key: "carbs_g", name: String(localized: "Carbs"), card: .food, stored: ["nutrition-csv:carbs_g"]),
        .init(key: "fat_g", name: String(localized: "Fat"), card: .food, stored: ["nutrition-csv:fat_g"]),
        .init(key: "water", name: String(localized: "Water"), card: .food, occasional: true),
    ]

    /// The weekly figures are stamped once a week; a month covers a strap left in a drawer for a while.
    private static let weekly = 30
    /// The same three months NOOP's own weight tile looks back over.
    private static let scales = 90

    /// The three scores have the dial and the two cards under it to themselves.
    static let headline: Set<String> = ["my-whoop:recovery", "my-whoop:sleep_performance", "my-whoop:strain"]

    // MARK: What the day's own records say

    /// Everything one day is worked out from. Nothing in here is later than the day itself.
    struct Records {
        var key = ""
        var isToday = true
        var row: DailyMetric?
        var days: [DailyMetric] = []
        var night: Night?
        var sleeps: [CachedSleepSession] = []
        var naps: [String: Double] = [:]
        var imported: [String: ImportedSleepFigures] = [:]
        var buckets: [HRBucket] = []
        var workouts: [WorkoutRow] = []
        /// Minutes in zones 1 to 5 over the day's sessions.
        var zones: [Double] = []
        var stress: [(day: String, value: Double)] = []
        /// Litres, when hydration is tracked.
        var water: Double?
    }

    /// The numbers the other tabs print for this day, from the same functions, so a figure on Today is the
    /// figure on the page it leads to.
    @MainActor static func own(_ r: Records) -> [String: Double] {
        var v: [String: Double] = [:]

        let beats = r.buckets.filter { $0.maxBpm > 0 }
        if !beats.isEmpty {
            v["min_hr"] = beats.map(\.minBpm).min()
            v["avg_hr"] = beats.map(\.bpm).reduce(0, +) / Double(beats.count)
            v["max_hr"] = beats.map(\.maxBpm).max()
        }

        if let night = r.night {
            let s = night.stages, asleep = s.asleep
            v["sleep_total_min"] = asleep
            v["in_bed_min"] = night.timeInBed
            v["sleep_efficiency"] = SleepModel.efficiencyPct(night, today: r.row)
            v["sleep_deep_min"] = s.deep
            v["sleep_rem_min"] = s.rem
            v["sleep_light_min"] = s.light
            if asleep > 0 {
                v["restorative_min"] = s.deep + s.rem
                v["restorative_pct"] = (s.deep + s.rem) / asleep * 100
            }
            v["wakeups"] = r.row?.disturbances.map(Double.init)
            let need = r.imported[r.key]?.needMin ?? SleepModel.sleepNeedMin(days: r.days)
            v["sleep_need_min"] = need
            if need > 0 { v["hours_vs_needed_pct"] = asleep / need * 100 }
            let ledger = SleepModel.debtLedger(days: r.days, napSleepMinByDay: r.naps)
            v["sleep_debt_min"] = ledger.isDebt ? ledger.magnitudeMin : 0
            v["sleep_consistency"] = r.imported[r.key]?.consistencyPct
                ?? SleepModel.consistencySeries(days: r.days, sleeps: r.sleeps, importedSleep: r.imported).latest
        }

        // The stress model scores the newest day that has vitals, which for an older day can be another one.
        if r.isToday || r.row?.restingHr != nil || r.row?.avgHrv != nil {
            v["stress"] = StressModel(days: r.days, stored: r.stress)?.score
        }

        let inZones = r.zones.reduce(0, +)
        if r.zones.count == 5, inZones > 0 {
            v["hr_zones13_min"] = r.zones[0] + r.zones[1] + r.zones[2]
            v["hr_zones45_min"] = r.zones[3] + r.zones[4]
            v["hr_zones_all_min"] = inZones
        }
        let lifted = r.workouts.filter { isStrength($0.sport) }.map(minutes).reduce(0, +)
        if lifted > 0 { v["strength_min"] = lifted }
        v["water"] = r.water
        return v
    }

    /// The same two words `WhoopImporter` sorts an imported session by.
    static func isStrength(_ sport: String) -> Bool {
        let s = sport.lowercased()
        return s.contains("strength") || s.contains("weight")
    }

    static func minutes(_ w: WorkoutRow) -> Double {
        (w.durationS ?? Double(max(0, w.endTs - w.startTs))) / 60
    }

    // MARK: One day, resolved

    /// Every measure that has a value on `day`: the day's own records first, then the stored history in the
    /// order the measure lists it. `apple` fills days an Apple Health sync kept only in its daily rows.
    static func figures(day: String, own: [String: Double], series: [String: [(day: String, value: Double)]],
                        apple: [AppleDaily] = [], notes: [String: String] = [:]) -> [DialFigure] {
        var out: [DialFigure] = all.compactMap { m -> DialFigure? in
            if let v = own[m.key], v.isFinite {
                return DialFigure(measure: m, value: v, page: m.stored.first { !(series[$0] ?? []).isEmpty }, note: notes[m.key])
            }
            let first = Self.day(day, minus: m.carry)
            for id in m.stored {
                let kept = series[id] ?? []
                if let v = kept.last(where: { $0.day <= day && $0.day >= first })?.value, v.isFinite {
                    return DialFigure(measure: m, value: v, page: id, note: notes[m.key])
                }
                if let v = apple.last(where: { $0.day <= day && $0.day >= first && appleValue(id, $0) != nil }).flatMap({ appleValue(id, $0) }) {
                    return DialFigure(measure: m, value: v, page: kept.isEmpty ? nil : id, note: notes[m.key])
                }
            }
            return nil
        }
        // The share belongs beside the time, not in a second cell with the same name.
        if let time = out.firstIndex(where: { $0.id == "restorative_min" }), let share = out.firstIndex(where: { $0.id == "restorative_pct" }) {
            out[time].note = "\(Int(out[share].value.rounded()))%"
            out.remove(at: share)
        }
        return out
    }

    /// Names of the metrics that have never had a value, for the last line of the page. What only another
    /// maker's band records is left out: without one it is not missing.
    static func missing(_ figures: [DialFigure], shown: Set<String>, series: [String: [(day: String, value: Double)]]) -> [String] {
        let have = Set(figures.map(\.id)).union(shown)
        return all.filter { m in
            !m.occasional && !have.contains(m.key)
                && m.stored.contains { !$0.hasPrefix("xiaomi-band:") }
                && m.stored.allSatisfy { (series[$0] ?? []).isEmpty }
        }.map(\.name)
    }

    private static func appleValue(_ id: String, _ d: AppleDaily) -> Double? {
        switch id {
        case "apple-health:steps":       return d.steps.map(Double.init)
        case "apple-health:active_kcal": return d.activeKcal
        case "apple-health:vo2max":      return d.vo2max
        case "apple-health:weight":      return d.weightKg
        default:                         return nil
        }
    }

    /// The day `n` days before a "yyyy-MM-dd" key, as a key.
    static func day(_ key: String, minus n: Int) -> String {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard n > 0, p.count == 3,
              let d = Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2] - n, hour: 12)) else { return key }
        return Repository.localDayKey(d)
    }

    // MARK: Print

    /// The number, and the small print beside it, in the units chosen in Settings.
    static func text(_ f: DialFigure, system: UnitSystem, temperature: TemperatureUnit) -> (value: String, unit: String) {
        let v = f.value
        func whole(_ x: Double) -> String { String(Int(x.rounded())) }
        func grouped(_ x: Double) -> String { Int(x.rounded()).formatted(.number.locale(AppLanguage.activeLocale)) }
        switch f.measure.key {
        case "min_hr", "avg_hr", "max_hr":           return (whole(v), "bpm")
        case "steps":                                return (grouped(v), "")
        case "wakeups", "vo2max", "vo2max_est", "body_age": return (whole(v), "")
        case "fitness_age":                          return (fitnessAgeBoundSymbol(v) + whole(v), "")
        case "water":                                return (String(format: "%.1f", v), f.note ?? "L")
        default: break
        }
        guard let d = f.measure.stored.first.flatMap({ id in MetricCatalog.all.first { $0.id == id } }) else { return (whole(v), f.note ?? "") }
        switch d.unit {
        case "min":  return (DialLogic.duration(minutes: v) ?? "", f.note ?? "")
        case "kcal": return (grouped(v), d.unit)
        case "kg":   return split(UnitFormatter.massFromKilograms(v, system: system))
        case "°C":   return split(SkinTempDisplay.format(v, fahrenheit: temperature == .fahrenheit, decimals: d.decimals))
        default:     return (d.decimals == 0 ? whole(v) : String(format: "%.\(d.decimals)f", v), f.note ?? d.unit)
        }
    }

    /// "74.0 kg" as the number and its unit.
    private static func split(_ s: String) -> (value: String, unit: String) {
        guard let at = s.firstIndex(of: " ") else { return (s, "") }
        return (String(s[..<at]), String(s[s.index(after: at)...]))
    }
}
