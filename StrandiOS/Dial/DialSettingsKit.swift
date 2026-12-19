#if os(iOS)
import SwiftUI
import StrandDesign

// MARK: - The settings kit
//
// What every settings page is built from: a page, a card, and one row for each kind of control. A row takes
// its name and its explanation from `DialSetting`, the same list the search looks through.
//
// The pages themselves are extensions of NOOP's own settings screens, at the end of each screen's file, so
// every control keeps the binding and the side effects it has there.

private struct DialMarkedKey: EnvironmentKey { static let defaultValue: DialSetting? = nil }

extension EnvironmentValues {
    /// The setting the search led to, so its row can show which one it is.
    var dialMarked: DialSetting? {
        get { self[DialMarkedKey.self] }
        set { self[DialMarkedKey.self] = newValue }
    }
}

struct DialSettingsScreen<Content: View>: View {
    let title: String
    var mark: DialSetting? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: DialMetric.gap) { content() }
                    .padding(.horizontal, DialMetric.side)
                    .padding(.top, 8)
                    .padding(.bottom, DialMetric.bottomRoom)
                    .frame(maxWidth: 700).frame(maxWidth: .infinity)
                    .id("dial.settings.end")
            }
            .scrollDismissesKeyboard(.interactively)
            .task {
                guard let mark else { return }
                // After the push has settled, or the page scrolls while it slides in.
                try? await Task.sleep(nanoseconds: 450_000_000)
                withAnimation(.snappy) { proxy.scrollTo(AnyHashable(mark), anchor: .center) }
            }
            #if DEBUG
            // Screenshots only: `--dial-bottom` shows the end of the page.
            .task {
                guard CommandLine.arguments.contains("--dial-bottom") else { return }
                for _ in 0..<8 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    proxy.scrollTo("dial.settings.end", anchor: .bottom)
                }
            }
            #endif
        }
        .environment(\.dialMarked, mark)
        .background(DialInk.page.ignoresSafeArea())
        .navigationTitle(title)
    }
}

/// A white card of rows, with a name above them when the page has several, and a word about all of them under it.
struct DialSetCard<Rows: View>: View {
    private let title: LocalizedStringKey?
    private let icon: String?
    private let blurb: String?
    private let rows: () -> Rows

    init(_ title: LocalizedStringKey? = nil, icon: String? = nil, blurb: String? = nil, @ViewBuilder rows: @escaping () -> Rows) {
        self.title = title; self.icon = icon; self.blurb = blurb; self.rows = rows
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                if let title {
                    HStack(spacing: 7) {
                        if let icon { Image(systemName: icon).font(.system(size: 14, weight: .semibold)).accessibilityHidden(true) }
                        Text(title).font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(DialInk.quiet)
                    .frame(minHeight: 38)
                    .accessibilityAddTraits(.isHeader)
                }
                // Each row draws the line above itself; the first one's is masked away, whichever row that is.
                VStack(alignment: .leading, spacing: 0) { rows() }
                    .mask { Rectangle().padding(.top, 1).padding(.horizontal, -DialMetric.side).padding(.bottom, -DialMetric.side) }
            }
            .padding(.vertical, -6)
            .dialCard()
            if let blurb { DialNote(blurb).padding(.horizontal, DialMetric.side) }
        }
    }
}

/// The frame of every row: the control, its explanation under it, and a hairline above.
struct DialSet<Control: View>: View {
    private let setting: DialSetting?
    private let note: String?
    private let control: () -> Control
    @Environment(\.dialMarked) private var marked
    @State private var lit = false

    init(_ setting: DialSetting, note: String? = nil, @ViewBuilder control: @escaping () -> Control) {
        self.setting = setting; self.control = control
        // An empty note stands for "this row says it itself".
        let words = note ?? setting.note
        self.note = words?.isEmpty == true ? nil : words
    }

    /// A row that is not a setting: a state, a figure, a list.
    init(@ViewBuilder plain control: @escaping () -> Control) {
        setting = nil; note = nil; self.control = control
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            control().frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            if let note { DialNote(note).padding(.top, -3).padding(.bottom, 12).padding(.trailing, 36) }
        }
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DialWorld.charge.wash)
                .padding(.horizontal, -8).opacity(lit ? 1 : 0)
        }
        .overlay(alignment: .top) { Rectangle().fill(DialInk.line).frame(height: 1) }
        .id(setting.map { AnyHashable($0) } ?? AnyHashable("dial.settings.row"))
        .task {
            guard let setting, marked == setting else { return }
            lit = true
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            withAnimation(.easeOut(duration: 0.8)) { lit = false }
        }
    }
}

struct DialSetName: View {
    let name: String
    init(_ name: String) { self.name = name }
    var body: some View { Text(verbatim: name).font(.body).foregroundStyle(DialInk.ink).multilineTextAlignment(.leading) }
}

/// A name with its control beside it, or under it at the accessibility text sizes.
struct DialPair<Control: View>: View {
    private let name: String
    private let control: () -> Control
    @Environment(\.dynamicTypeSize) private var typeSize
    init(_ name: String, @ViewBuilder control: @escaping () -> Control) { self.name = name; self.control = control }

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                DialSetName(name)
                HStack(spacing: 12) { control() }
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 12) {
                DialSetName(name)
                Spacer(minLength: 4)
                control()
            }
        }
    }
}

/// The opening sentence, and the rest when it is asked for.
struct DialNote: View {
    let text: String
    @State private var open = false
    init(_ text: String) { self.text = text }

    var body: some View {
        let cut = DialLogic.opening(text)
        (Text(verbatim: open ? text : cut.first)
            + Text(verbatim: cut.rest.isEmpty ? "" : " ")
            + Text(verbatim: cut.rest.isEmpty ? "" : open ? String(localized: "Less") : String(localized: "More"))
                .fontWeight(.semibold).foregroundStyle(DialWorld.charge.ink))
            .font(.footnote).foregroundStyle(DialInk.quiet)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
            .onTapGesture { if !cut.rest.isEmpty { withAnimation(.snappy(duration: 0.25)) { open.toggle() } } }
            .accessibilityAddTraits(cut.rest.isEmpty ? [] : .isButton)
    }
}

/// Something the person has to know before the row above it can work.
struct DialWarning: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 13)).accessibilityHidden(true)
            Text(verbatim: text).font(.footnote).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(DialWorld.effort.ink)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Words on their own, with no control.
struct DialWords: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { DialSet(plain: { DialNote(text).padding(.vertical, 12) }) }
}

// MARK: - Controls

struct DialSwitch: View {
    private let setting: DialSetting
    private let note: String?
    @Binding private var isOn: Bool
    init(_ setting: DialSetting, _ isOn: Binding<Bool>, note: String? = nil) { self.setting = setting; self.note = note; _isOn = isOn }

    var body: some View {
        DialSet(setting, note: note) { Toggle(isOn: $isOn) { DialSetName(setting.title) }.tint(DialWorld.charge.ink) }
    }
}

/// One of a few. The whole row opens the menu.
struct DialPick<Value: Hashable>: View {
    private let setting: DialSetting
    private let note: String?
    @Binding private var value: Value
    private let options: [(value: Value, name: String)]
    init(_ setting: DialSetting, _ value: Binding<Value>, _ options: [(value: Value, name: String)], note: String? = nil) {
        self.setting = setting; self.note = note; _value = value; self.options = options
    }

    var body: some View {
        DialSet(setting, note: note) {
            Menu {
                Picker(setting.title, selection: $value) {
                    ForEach(options, id: \.value) { Text(verbatim: $0.name).tag($0.value) }
                }
                .pickerStyle(.inline).labelsHidden()
            } label: {
                DialPair(setting.title) {
                    HStack(spacing: 8) {
                        Text(verbatim: options.first { $0.value == value }?.name ?? "").font(.body).foregroundStyle(DialInk.quiet).lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 12, weight: .semibold)).foregroundStyle(DialInk.quiet)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .tint(DialInk.ink)
        }
    }
}

/// A number with a minus and a plus. A side without an action is greyed out.
struct DialStep: View {
    typealias Ways = (up: (() -> Void)?, down: (() -> Void)?)
    private let setting: DialSetting
    private let value: String
    private let ways: Ways
    private let note: String?
    init(_ setting: DialSetting, value: String, _ ways: Ways, note: String? = nil) {
        self.setting = setting; self.value = value; self.ways = ways; self.note = note
    }

    var body: some View {
        DialSet(setting, note: note) {
            DialPair(setting.title) {
                Text(verbatim: value).font(.body).foregroundStyle(DialInk.quiet).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                Stepper(setting.title, onIncrement: ways.up, onDecrement: ways.down).labelsHidden().fixedSize()
                    .accessibilityLabel(Text(verbatim: setting.title)).accessibilityValue(Text(verbatim: value))
            }
        }
    }

    /// Steps a number between two ends.
    static func through(_ v: Binding<Double>, by step: Double, _ ends: ClosedRange<Double>) -> Ways {
        (up: v.wrappedValue >= ends.upperBound ? nil : { v.wrappedValue = min(ends.upperBound, v.wrappedValue + step) },
         down: v.wrappedValue <= ends.lowerBound ? nil : { v.wrappedValue = max(ends.lowerBound, v.wrappedValue - step) })
    }

    static func through(_ v: Binding<Int>, by step: Int, _ ends: ClosedRange<Int>) -> Ways {
        (up: v.wrappedValue >= ends.upperBound ? nil : { v.wrappedValue = min(ends.upperBound, v.wrappedValue + step) },
         down: v.wrappedValue <= ends.lowerBound ? nil : { v.wrappedValue = max(ends.lowerBound, v.wrappedValue - step) })
    }
}

struct DialSlide: View {
    private let setting: DialSetting
    private let value: String
    @Binding private var at: Double
    private let ends: ClosedRange<Double>
    private let step: Double
    private let done: () -> Void
    init(_ setting: DialSetting, value: String, _ at: Binding<Double>, _ ends: ClosedRange<Double>, step: Double, done: @escaping () -> Void = {}) {
        self.setting = setting; self.value = value; _at = at; self.ends = ends; self.step = step; self.done = done
    }

    var body: some View {
        DialSet(setting) {
            VStack(spacing: 0) {
                HStack {
                    DialSetName(setting.title)
                    Spacer(minLength: 8)
                    Text(verbatim: value).font(.body).foregroundStyle(DialInk.quiet).monospacedDigit()
                }
                .frame(minHeight: 46)
                .accessibilityHidden(true)
                Slider(value: $at, in: ends, step: step) { editing in if !editing { done() } }
                    .tint(DialWorld.charge.ink).padding(.bottom, 12)
                    .accessibilityLabel(Text(verbatim: setting.title)).accessibilityValue(Text(verbatim: value))
            }
        }
    }
}

/// A time of day, kept as minutes after midnight.
struct DialTime: View {
    private let setting: DialSetting
    private let note: String?
    @Binding private var minutes: Int
    /// Takes the day back to the usual time, when it has one of its own.
    private let clear: (() -> Void)?
    init(_ setting: DialSetting, _ minutes: Binding<Int>, note: String? = nil, clear: (() -> Void)? = nil) {
        self.setting = setting; self.note = note; _minutes = minutes; self.clear = clear
    }

    var body: some View {
        DialSet(setting, note: note) {
            DialPair(setting.title) {
                if let clear {
                    Button(action: clear) {
                        Image(systemName: "arrow.uturn.backward").font(.system(size: 14, weight: .semibold)).foregroundStyle(DialInk.quiet)
                            .frame(width: 36, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(DialPress())
                    .accessibilityLabel("Use the usual time")
                }
                DatePicker(setting.title, selection: time, displayedComponents: .hourAndMinute).labelsHidden().tint(DialWorld.charge.ink)
            }
        }
    }

    private var time: Binding<Date> {
        Binding(get: { Calendar.current.date(from: DateComponents(hour: minutes / 60, minute: minutes % 60)) ?? Date() },
                set: { date in
                    let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                    minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
                })
    }
}

struct DialField<Trailing: View>: View {
    private let setting: DialSetting
    private let hint: String
    @Binding private var text: String
    private let trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) private var typeSize
    init(_ setting: DialSetting, _ text: Binding<String>, hint: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.setting = setting; self.hint = hint; _text = text; self.trailing = trailing
    }

    var body: some View {
        DialSet(setting) {
            DialPair(setting.title) {
                TextField(hint, text: $text)
                    .font(.body).foregroundStyle(DialInk.ink).multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                    .autocorrectionDisabled().submitLabel(.done)
                    .padding(.horizontal, 10).frame(minHeight: 36).frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 190)
                    .background(DialInk.track, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityLabel(Text(verbatim: setting.title))
                trailing()
            }
        }
    }
}

extension DialField where Trailing == EmptyView {
    init(_ setting: DialSetting, _ text: Binding<String>, hint: String) {
        self.init(setting, text, hint: hint) { EmptyView() }
    }
}

/// What a row that does something or leads somewhere looks like.
struct DialDoLabel: View {
    let icon: String
    let name: String
    var detail: String? = nil
    var busy = false
    var opens = true
    var tint: Color = DialInk.ink
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let under = typeSize.isAccessibilitySize
        HStack(spacing: 13) {
            Image(systemName: icon).font(.system(size: 17, weight: .medium)).foregroundStyle(tint == DialInk.ink ? DialInk.quiet : tint).frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name).font(.body).foregroundStyle(tint)
                if under, let detail { Text(verbatim: detail).font(.subheadline).foregroundStyle(DialInk.quiet) }
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, under ? 8 : 0)
            Spacer(minLength: 8)
            if busy { ProgressView() } else if !under, let detail { Text(verbatim: detail).font(.subheadline).foregroundStyle(DialInk.quiet).lineLimit(1) }
            if opens, !busy {
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DialInk.quiet.opacity(0.7))
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }
}

/// A row that does something. The arrow is only there when it opens something.
struct DialDo: View {
    private let setting: DialSetting
    private let icon: String
    private let detail: String?
    private let note: String?
    private let busy: Bool
    private let opens: Bool
    private let off: Bool
    private let removes: Bool
    private let action: () -> Void
    init(_ setting: DialSetting, _ icon: String, detail: String? = nil, note: String? = nil, busy: Bool = false, opens: Bool = false,
         off: Bool = false, removes: Bool = false, action: @escaping () -> Void) {
        self.setting = setting; self.icon = icon; self.detail = detail; self.note = note
        self.busy = busy; self.opens = opens; self.off = off; self.removes = removes; self.action = action
    }

    var body: some View {
        DialSet(setting, note: note) {
            Button(role: removes ? .destructive : nil, action: action) {
                DialDoLabel(icon: icon, name: setting.title, detail: detail, busy: busy, opens: opens, tint: removes ? DialWorld.body.ink : DialInk.ink)
            }
            .buttonStyle(DialPress())
            .disabled(busy || off)
            .opacity(off && !busy ? 0.45 : 1)
        }
    }
}

/// A row that leads to one of the app's own pages.
struct DialGoRow<Page: View>: View {
    private let setting: DialSetting
    private let icon: String
    private let detail: String?
    private let page: () -> Page
    init(_ setting: DialSetting, _ icon: String, detail: String? = nil, @ViewBuilder page: @escaping () -> Page) {
        self.setting = setting; self.icon = icon; self.detail = detail; self.page = page
    }

    var body: some View {
        DialSet(setting) {
            NavigationLink {
                page().navigationBarTitleDisplayMode(.inline).toolbarBackground(.hidden, for: .navigationBar)
            } label: {
                DialDoLabel(icon: icon, name: setting.title, detail: detail)
            }
            .buttonStyle(DialPress())
        }
    }
}

/// The result of the last thing a row did.
struct DialSaid: View {
    let text: String
    var bad = false
    init(_ text: String, bad: Bool = false) { self.text = text; self.bad = bad }
    var body: some View {
        Text(verbatim: text).font(.footnote).foregroundStyle(bad ? DialWorld.effort.ink : DialWorld.charge.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 12)
    }
}
#endif
