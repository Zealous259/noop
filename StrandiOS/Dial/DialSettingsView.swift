#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopProtocol

// MARK: - Settings
//
// One page that leads to every setting, behind the gear on each tab: search, the person, then the pages in
// groups. `DialSettingsPage` names them; the pages themselves sit with NOOP's own settings screens.

struct DialSettingsView: View {
    @EnvironmentObject private var profile: ProfileStore
    @EnvironmentObject private var repo: Repository
    @AppStorage(DialDesign.key) private var dialDesign = true
    @AppStorage(UnitPrefs.systemKey) private var systemRaw = UnitSystem.metric.rawValue
    @AppStorage("selectedWhoopModel") private var modelRaw = WhoopModel.whoop4.rawValue
    @State private var find = ""
    @FocusState private var finding: Bool

    var body: some View {
        DialSettingsScreen(title: String(localized: "Settings")) {
            field
            if find.trimmingCharacters(in: .whitespaces).isEmpty {
                you
                DialRows {
                    DialDevicesRow()
                    DialPageRow(page: .connection)
                    DialPageRow(page: .alarms)
                    DialPageRow(page: .automations)
                    DialPageRow(page: .power, last: true)
                }
                DialRows {
                    DialPageRow(page: .units)
                    DialPageRow(page: .look)
                    DialPageRow(page: .notify, last: true)
                }
                DialRows {
                    DialPageRow(page: .trackers)
                    DialPageRow(page: .scoring, last: true)
                }
                DialRows {
                    screen("heart", "Apple Health", .appleHealth)
                    DialPageRow(page: .sources)
                    DialPageRow(page: .backup)
                    screen("square.stack.3d.up", "All devices together", .fusedRecord)
                    DialPageRow(page: .shortcuts, last: true)
                }
                DialRows {
                    DialPageRow(page: .about)
                    screen("list.bullet.rectangle", "What NOOP can and cannot read", .noopLimitations)
                    DialPageRow(page: .tests)
                    screen("rectangle.stack", "NOOP's own settings page", .settings)
                    newDesign
                }
            } else {
                found
            }
        }
    }

    private var field: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .medium)).accessibilityHidden(true)
            TextField("Find a setting", text: $find, prompt: Text("Find a setting").foregroundStyle(DialInk.quiet)).font(.body).foregroundStyle(DialInk.ink)
                .focused($finding).submitLabel(.search).autocorrectionDisabled()
            if !find.isEmpty {
                Button { find = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 17)).frame(width: 32, height: 44).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("Clear")
            }
        }
        .foregroundStyle(DialInk.quiet)
        .padding(.leading, 14).padding(.trailing, find.isEmpty ? 14 : 6)
        .frame(minHeight: DialMetric.control)
        .dialLift(Capsule(), DialInk.card, shade: 0.08, radius: 10, drop: 6)
        .overlay { Capsule().strokeBorder(DialWorld.charge.ink, lineWidth: 2.5).opacity(finding ? 1 : 0) }
        .onTapGesture { finding = true }
    }

    private var you: some View {
        NavigationLink(value: DialRoute.setting(.profile)) {
            HStack(spacing: 14) {
                DialFace(size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text("You").font(.title3.bold()).foregroundStyle(DialInk.ink)
                    Text(verbatim: brief).font(.subheadline).foregroundStyle(DialInk.quiet).monospacedDigit()
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DialInk.quiet.opacity(0.7))
                    .accessibilityHidden(true)
            }
            .dialCard(padding: 14)
        }
        .buttonStyle(DialPress())
    }

    private var brief: String {
        let system = UnitSystem(rawValue: systemRaw) ?? .metric
        return [String(profile.age), UnitFormatter.massFromKilograms(profile.weightKg, system: system),
                UnitFormatter.heightFromCentimeters(profile.heightCm, system: system)].joined(separator: ", ")
    }

    private func screen(_ icon: String, _ title: LocalizedStringKey, _ to: MoreDestination) -> some View {
        NavigationLink(value: DialRoute.screen(to)) { DialRowLabel(icon: icon, title: title) }
    }

    private var newDesign: some View {
        Toggle(isOn: $dialDesign) {
            HStack(spacing: 13) {
                Image(systemName: "dial.medium").font(.system(size: 17, weight: .medium)).foregroundStyle(DialInk.quiet).frame(width: 26)
                    .accessibilityHidden(true)
                Text("New design").font(.body).foregroundStyle(DialInk.ink)
            }
        }
        .tint(DialWorld.charge.ink)
        .frame(minHeight: 50)
    }

    /// Rows this strap has no use for, so the search cannot lead to a page without them.
    private var absent: Set<DialSetting> {
        var out: Set<DialSetting> = []
        if !repo.activeDeviceIsOura { out.formUnion([.ouraday, .onset, .mask, .ouraUser, .ouraFeatures]) }
        if modelRaw != WhoopModel.whoop5mg.rawValue {
            out.formUnion([.motion, .probes, .cast2, .r22, .ecg, .trace])
            if !repo.activeDeviceIsOura { out.insert(.spo2est) }
        } else {
            out.insert(.strapname)
        }
        if !profile.cycleAwarenessApplies { out.formUnion([.cycleshow, .cycle]) }
        return out
    }

    @ViewBuilder private var found: some View {
        let hits = DialSettingsPage.find(find, without: absent)
        if hits.isEmpty {
            Text("Nothing by that name").font(.body).foregroundStyle(DialInk.quiet).frame(maxWidth: .infinity).padding(.top, 40)
        } else {
            DialRows {
                ForEach(hits, id: \.self) { hit in
                    NavigationLink(value: DialRoute.setting(hit.page, mark: hit.setting)) {
                        HStack(spacing: 13) {
                            Image(systemName: hit.page.icon).font(.system(size: 17, weight: .medium)).foregroundStyle(DialInk.quiet).frame(width: 26)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: hit.setting?.title ?? hit.page.title).font(.body).foregroundStyle(DialInk.ink)
                                if hit.setting != nil { Text(verbatim: hit.page.title).font(.footnote).foregroundStyle(DialInk.quiet) }
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(DialInk.quiet.opacity(0.7))
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: 50)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) {
                            if hit != hits.last { Rectangle().fill(DialInk.line).frame(height: 1).padding(.leading, 39) }
                        }
                    }
                }
            }
        }
    }
}

/// One page, built from the screen that owns its settings.
struct DialSettingHost: View {
    let page: DialSettingsPage
    var mark: DialSetting? = nil

    var body: some View {
        DialSettingsScreen(title: page.title, mark: mark) {
            switch page {
            case .profile, .units, .look, .notify, .connection, .trackers, .scoring, .about:
                SettingsView(dialPage: page)
            case .alarms:      SmartAlarmView(dial: true)
            case .automations: AutomationsView(dial: true)
            case .power:       PowerSavingView(dial: true)
            case .sources:     DataSourcesView(dial: true)
            case .backup:
                BackupSyncView(dial: true)
                SettingsView(dialPage: .backup)
            case .shortcuts:
                SiriShortcutsSettingsView(dial: true)
                ShortcutExportSettingsView(dial: true)
            case .tests:
                TestCentreView(dial: true)
                SettingsView(dialPage: .tests)
            }
        }
    }
}

// MARK: - Rows that lead to a page

/// A card of rows.
struct DialRows<Rows: View>: View {
    @ViewBuilder var rows: () -> Rows
    var body: some View {
        VStack(spacing: 0) { rows() }
            .buttonStyle(DialPress())
            .padding(.vertical, -6)
            .dialCard()
    }
}

/// A page's row, with what it is set to now when one word says it.
struct DialPageRow: View {
    let page: DialSettingsPage
    var last = false
    @EnvironmentObject private var behavior: BehaviorStore
    @AppStorage(UnitPrefs.systemKey) private var systemRaw = UnitSystem.metric.rawValue
    @AppStorage(AppearanceMode.storageKey) private var appearanceRaw = AppearanceMode.system.rawValue
    @AppStorage(PuffinExperiment.powerSavingKey) private var powerSaving = false
    @AppStorage("notif.masterEnabled") private var wristAlerts = false

    var body: some View {
        NavigationLink(value: DialRoute.setting(page)) {
            if page == .connection {
                DialBatteryRow(page: page, last: last)
            } else {
                DialRowLabel(icon: page.icon, title: LocalizedStringKey(page.title), detail: detail, last: last)
            }
        }
    }

    private var detail: String? {
        switch page {
        case .alarms:
            guard behavior.smartAlarmEnabled,
                  let next = AppModel.nextSmartAlarmDate(minutes: behavior.smartAlarmMinutes, weekdays: behavior.smartAlarmWeekdays,
                                                         overrides: WindDownNudge.perDayWakeOverrides) else { return String(localized: "Off") }
            return AppClock.hourMinute(next)
        case .automations: return wristAlerts ? String(localized: "On") : nil
        case .power:       return powerSaving ? String(localized: "On") : String(localized: "Off")
        case .units:       return (UnitSystem(rawValue: systemRaw) ?? .metric) == .imperial ? String(localized: "Imperial") : String(localized: "Metric")
        case .look:        return AppearanceMode(rawValue: appearanceRaw)?.label
        case .backup:      return FolderBackup.autoEnabled ? String(localized: "Daily") : nil
        case .about:       return UpdateWatch.installedVersion
        default:           return nil
        }
    }
}

/// Its own view, because the live state changes every second while the strap streams.
private struct DialBatteryRow: View {
    let page: DialSettingsPage
    let last: Bool
    @EnvironmentObject private var live: LiveState

    private var detail: String {
        if case .charge(let pct, _, _) = LiquidTodayView.StrapBatteryDisplay.resolve(
            activeIsWhoop: live.activeIsWhoop, connected: live.connected, batteryPct: live.batteryPct,
            charging: live.charging, ringPct: live.ouraBatteryPct, ringCharging: live.ouraWearState == .charging) { return "\(Int(pct.rounded()))%" }
        return live.connected ? String(localized: "Connected") : String(localized: "Not connected")
    }

    var body: some View { DialRowLabel(icon: page.icon, title: LocalizedStringKey(page.title), detail: detail, last: last) }
}

/// The person's photo, or a figure on the strap's grey.
struct DialFace: View {
    let size: CGFloat
    @EnvironmentObject private var profile: ProfileStore
    var body: some View {
        Group {
            if profile.hasAvatar {
                ProfileAvatarView(imageData: profile.avatarImageData, size: size)
            } else {
                Image(systemName: "person").font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(.white)
                    .frame(width: size, height: size).background(DialWorld.strap.stage, in: Circle())
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
