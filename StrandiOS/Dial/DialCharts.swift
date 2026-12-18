#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics

// MARK: - Charts for the dial cards
//
// Small, quiet and drawn once per data change. Each has one job and a spoken summary; the detailed charts
// they lead to are the app's existing ones.

/// The night as blocks on four levels, awake at the top.
struct DialNightStrip: View {
    let intervals: [SleepInterval]
    var lane: CGFloat = 13
    var bar: CGFloat = 11

    private func level(_ s: SleepStage) -> CGFloat {
        switch s { case .awake: return 0; case .rem: return 1; case .light: return 2; case .deep: return 3 }
    }

    var body: some View {
        Canvas { ctx, size in
            guard let end = intervals.map(\.end).max(), end > 0 else { return }
            for iv in intervals {
                let x = iv.start / end * size.width
                let w = max(2, (iv.end - iv.start) / end * size.width - 1)
                let r = CGRect(x: x, y: level(iv.stage) * lane, width: w, height: bar)
                ctx.fill(Path(roundedRect: r, cornerRadius: min(bar * 0.22, w / 2)), with: .color(DialInk.stage(iv.stage)))
            }
        }
        .frame(height: lane * 3 + bar)
        .accessibilityElement()
        .accessibilityLabel(Text("Sleep stages through the night"))
    }
}

/// Midnight to midnight, each bar from the lowest to the highest beat in its ten minutes.
struct DialHeartStrip: View {
    let bars: [DialLogic.HeartBar]
    let dayStart: Int
    let workouts: [ClosedRange<Int>]
    var height: CGFloat = 92

    private var scale: (lo: Double, hi: Double) {
        let lo = bars.map(\.low).min() ?? 40, hi = bars.map(\.high).max() ?? 120
        return (max(25, lo - 4), max(hi + 4, lo + 45))
    }

    var body: some View {
        VStack(spacing: 5) {
            Canvas { ctx, size in
                let s = scale
                let room: CGFloat = size.height - 6
                let y: (Double) -> CGFloat = { b in
                    let k = CGFloat((b - s.lo) / (s.hi - s.lo))
                    return size.height - 3 - k * room
                }
                ctx.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)), with: .color(DialInk.line))
                for b in bars {
                    let x: CGFloat = CGFloat(b.startTs - dayStart + 300) / 86_400 * size.width
                    guard x >= 0, x <= size.width else { continue }
                    let working = workouts.contains { $0.contains(b.startTs + 300) }
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: y(b.low)))
                    p.addLine(to: CGPoint(x: x, y: min(y(b.high), y(b.low) - 1)))
                    ctx.stroke(p, with: .color(working ? DialWorld.body.ink : DialWorld.body.ink.opacity(0.42)),
                               style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
            .frame(height: height - 20)
            HStack {
                ForEach([0, 6, 12, 18], id: \.self) { h in
                    Text(verbatim: "\(h)").frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .font(.caption).foregroundStyle(DialInk.quiet)
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Heart rate today, lowest \(Int(scale.lo + 4)), highest \(Int((bars.map(\.high).max() ?? 0)))"))
    }
}

/// Effort so far, with today's target marked on the track.
struct DialEffortBar: View {
    let effort: Double?
    let target: ClosedRange<Double>?

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(DialInk.track)
                if let target {
                    Rectangle().fill(DialWorld.effort.ink.opacity(0.28))
                        .frame(width: w * (target.upperBound - target.lowerBound) / 100)
                        .offset(x: w * target.lowerBound / 100)
                }
                if let effort, effort > 0 {
                    Capsule().fill(DialWorld.effort.ink).frame(width: max(18, w * min(effort, 100) / 100))
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: 18)
        .accessibilityHidden(true)
    }
}

/// Hours slept on seven nights against the hours needed.
struct DialWeekBars: View {
    struct Night: Identifiable { let id: String; let letter: String; let minutes: Double?; let latest: Bool }
    let nights: [Night]
    let need: Double

    var body: some View {
        let top = max(need, nights.compactMap(\.minutes).max() ?? 0) * 1.08
        VStack(spacing: 7) {
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(nights) { n in
                        UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6, style: .continuous)
                            .fill(n.latest ? DialWorld.rest.ink : DialWorld.rest.ink.opacity(0.32))
                            .frame(width: 22, height: n.minutes.map { max(3, 92 * $0 / top) } ?? 0)
                            .frame(maxWidth: .infinity)
                    }
                }
                Line().stroke(DialInk.ink, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    .frame(height: 1.5)
                    .offset(y: -92 * need / top)
            }
            .frame(height: 96, alignment: .bottom)
            HStack(spacing: 0) {
                ForEach(nights) { n in
                    Text(n.letter).font(.footnote.weight(n.latest ? .semibold : .regular))
                        .foregroundStyle(n.latest ? DialInk.ink : DialInk.quiet).frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Hours slept on the last seven nights"))
        .accessibilityValue(Text(nights.compactMap { n in DialLogic.duration(minutes: n.minutes).map { "\(n.letter) \($0)" } }.joined(separator: ", ")))
    }

    private struct Line: Shape {
        func path(in r: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.width, y: r.midY)) }
        }
    }
}

/// Minutes in each heart rate zone, hardest first.
struct DialZoneBars: View {
    /// Index 0 is zone 1.
    let minutes: [Double]

    var body: some View {
        let most = max(minutes.max() ?? 0, 1)
        VStack(spacing: 9) {
            ForEach((0..<min(5, minutes.count)).reversed(), id: \.self) { i in
                HStack(spacing: 10) {
                    Text(verbatim: "\(i + 1)").font(.subheadline.weight(.semibold)).frame(width: 12)
                    GeometryReader { g in
                        Capsule().fill(DialWorld.effort.ink.opacity(0.28 + 0.18 * Double(i)))
                            .frame(width: minutes[i] > 0 ? max(14, g.size.width * minutes[i] / most) : 0)
                    }
                    .frame(height: 14)
                    Text(DialLogic.duration(minutes: minutes[i]) ?? "0").font(.subheadline).monospacedDigit()
                        .foregroundStyle(DialInk.quiet).frame(width: 66, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(DialInk.ink)
    }
}

/// Recent load (the line) inside the band that longer-term fitness supports.
struct DialLoadChart: View {
    let points: [TrainingLoadEngine.Point]

    var body: some View {
        Canvas { ctx, size in
            guard points.count > 1 else { return }
            let peaks: [Double] = points.map { max($0.acuteLoad, $0.chronicLoad * 1.3) }
            let floors: [Double] = points.map { min($0.acuteLoad, $0.chronicLoad * 0.8) }
            let hi: Double = max(peaks.max() ?? 1, 1) * 1.04
            let lo: Double = max(0, (floors.min() ?? 0) * 0.94)
            let span: Double = max(hi - lo, 1)
            let wide: CGFloat = size.width - 12, tall: CGFloat = size.height - 10, steps = CGFloat(points.count - 1)
            let x: (Int) -> CGFloat = { i in CGFloat(i) / steps * wide + 2 }
            let y: (Double) -> CGFloat = { v in size.height - 4 - CGFloat((v - lo) / span) * tall }
            var band = Path()
            for (i, p) in points.enumerated() {
                let q = CGPoint(x: x(i), y: y(p.chronicLoad * 1.3))
                i == 0 ? band.move(to: q) : band.addLine(to: q)
            }
            for (i, p) in points.enumerated().reversed() { band.addLine(to: CGPoint(x: x(i), y: y(p.chronicLoad * 0.8))) }
            band.closeSubpath()
            ctx.fill(band, with: .color(DialWorld.effort.ink.opacity(0.14)))
            var line = Path()
            for (i, p) in points.enumerated() {
                let q = CGPoint(x: x(i), y: y(p.acuteLoad))
                i == 0 ? line.move(to: q) : line.addLine(to: q)
            }
            ctx.stroke(line, with: .color(DialWorld.effort.ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            if let last = points.last {
                let c = CGPoint(x: x(points.count - 1), y: y(last.acuteLoad))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14)), with: .color(DialInk.card))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)), with: .color(DialWorld.effort.ink))
            }
        }
        .frame(height: 92)
        .accessibilityHidden(true)
    }
}

/// The last fortnight of one vital, ending in a dot for the latest.
struct DialSpark: View {
    let values: [Double]
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            // Two or three nights make a slanted line that looks like a trend and is not one.
            guard values.count > 3, let lo = values.min(), let hi = values.max() else { return }
            let span = max(hi - lo, 0.0001)
            let wide: CGFloat = size.width - 10, tall: CGFloat = size.height - 12, steps = CGFloat(values.count - 1)
            let pt: (Int) -> CGPoint = { i in
                let k = CGFloat((values[i] - lo) / span)
                return CGPoint(x: CGFloat(i) / steps * wide + 2, y: size.height - 6 - k * tall)
            }
            var p = Path()
            p.move(to: pt(0))
            for i in 1..<values.count { p.addLine(to: pt(i)) }
            ctx.stroke(p, with: .color(DialInk.quiet.opacity(0.7)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            let c = pt(values.count - 1)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)), with: .color(tint))
        }
        .accessibilityHidden(true)
    }
}

/// Stress for each waking hour so far.
struct DialStressBars: View {
    let hours: [DaytimeStress.HourPoint]

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(0..<24, id: \.self) { h in
                let level = hours.last(where: { $0.hour == h })?.level
                UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3, style: .continuous)
                    .fill(level == nil ? DialInk.track : DialWorld.body.ink.opacity((level ?? 0) >= 2 ? 1 : 0.45))
                    .frame(height: level.map { max(5, 48 * $0 / 3) } ?? 3)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 48, alignment: .bottom)
        .accessibilityElement()
        .accessibilityLabel(Text("Stress by hour today"))
    }
}
#endif
