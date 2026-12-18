#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics

// MARK: - Where the dial tabs lead

/// Pushes from the dial tabs that `TabRoute` has no case for. Values, not closures, so re-tapping a tab can
/// pop back to its root.
enum DialRoute: Hashable {
    case strap
    case trends
    case workout(start: Int, sport: String, source: String)
    case screen(MoreDestination)
}

extension View {
    /// Apply once per dial tab stack, beside `tabRouteDestinations()`.
    func dialRouteDestinations() -> some View {
        navigationDestination(for: DialRoute.self) { route in
            Group {
                switch route {
                case .strap:   DialStrapView()
                case .trends:  TrendsView()
                case .workout(let start, let sport, let source): DialWorkoutHost(start: start, sport: sport, source: source)
                case .screen(let d): d.destination
                }
            }
            .background(StrandPalette.surfaceBase.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }
}

/// Everything that is not about today: the strap, where data comes from and goes, and the app itself.
struct DialStrapView: View {
    @AppStorage(DialDesign.key) private var dialDesign = true

    var body: some View {
        ScrollView {
            VStack(spacing: DialMetric.gap) {
                DialStrapHeader()
                group {
                    DialDevicesRow()
                    link("alarm", "Alarms", .alarms)
                    link("wand.and.stars", "Automations and buzzes", .automations)
                    link("battery.25percent", "Power saving", .powerSaving, last: true)
                }
                group {
                    link("heart", "Apple Health", .appleHealth)
                    link("square.and.arrow.down", "Import and sources", .dataSources)
                    link("externaldrive.badge.icloud", "Backup", .backupSync)
                    link("square.stack.3d.up", "All devices together", .fusedRecord)
                    link("figure.walk.motion", "Mi Band", .miBand)
                    link("square.and.arrow.up", "Shortcuts export", .shortcutsExport)
                    link("mic", "Siri and Shortcuts", .siriShortcuts, last: true)
                }
                group {
                    link("gearshape", "Settings", .settings)
                    link("list.bullet.rectangle", "What NOOP can and cannot read", .noopLimitations)
                    link("stethoscope", "Test Centre", .testCentre)
                    Toggle(isOn: $dialDesign) {
                        HStack(spacing: 13) {
                            Image(systemName: "dial.medium").font(.system(size: 17, weight: .medium)).foregroundStyle(DialInk.quiet).frame(width: 26)
                            Text("New design").font(.body).foregroundStyle(DialInk.ink)
                        }
                    }
                    .tint(DialWorld.charge.ink)
                    .frame(minHeight: 50)
                }
            }
            .padding(.horizontal, DialMetric.side)
            .padding(.bottom, DialMetric.bottomRoom)
            .frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .background(DialInk.page.ignoresSafeArea())
        .navigationTitle("Strap")
    }

    private func group<V: View>(@ViewBuilder _ rows: () -> V) -> some View {
        VStack(spacing: 0) { rows() }
            .buttonStyle(DialPress())
            .padding(.vertical, -6)
            .dialCard()
    }

    private func link(_ icon: String, _ title: LocalizedStringKey, _ to: MoreDestination, last: Bool = false) -> some View {
        NavigationLink(value: DialRoute.screen(to)) { DialRowLabel(icon: icon, title: title, last: last) }
    }

}

/// Devices keeps its own sheet, opened through the router like everywhere else in the app.
private struct DialDevicesRow: View {
    @EnvironmentObject private var router: NavRouter
    var body: some View {
        Button { router.openDevices() } label: { DialRowLabel(icon: "applewatch.side.right", title: "Devices") }
    }
}

/// Battery, connection and the last sync, with one button. Observes the live state on its own so the list
/// below stays still.
private struct DialStrapHeader: View {
    @EnvironmentObject private var live: LiveState
    @EnvironmentObject private var ble: BLEManager

    private var battery: Double? {
        if case .charge(let pct, _, _) = LiquidTodayView.StrapBatteryDisplay.resolve(
            activeIsWhoop: live.activeIsWhoop, connected: live.connected, batteryPct: live.batteryPct,
            charging: live.charging, ringPct: live.ouraBatteryPct, ringCharging: live.ouraWearState == .charging) { return pct }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let battery {
                HStack(alignment: .lastTextBaseline) {
                    Text(verbatim: "\(Int(battery.rounded()))%")
                        .font(.system(size: 56, weight: .bold)).tracking(-2).monospacedDigit()
                    Spacer()
                    if live.charging == true { Image(systemName: "bolt.fill").font(.title2) }
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.18))
                        Capsule().fill(.white).frame(width: max(10, g.size.width * battery / 100))
                    }
                }
                .frame(height: 10)
                .accessibilityHidden(true)
            } else {
                // No link, or no reading yet: the state itself is the headline, never a stale number.
                Image(systemName: live.connected ? "applewatch.side.right" : "applewatch.slash")
                    .font(.system(size: 40, weight: .medium))
                    .accessibilityHidden(true)
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(live.connectionStatusLabel).font(.headline)
                    Text(syncLine).font(.subheadline).opacity(0.85)
                }
                Spacer(minLength: 8)
                Button { ble.syncNow() } label: {
                    DialActionLabel(icon: "arrow.triangle.2.circlepath", title: live.backfilling ? String(localized: "Syncing") : String(localized: "Sync"), world: .strap)
                }
                .buttonStyle(DialPress())
                .disabled(!live.historyReady || live.backfilling)
                .opacity(live.historyReady ? 1 : 0.5)
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(DialWorld.strap.stage, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 10)
        .padding(.top, 8)
        .accessibilityElement(children: .contain)
    }

    private var syncLine: String {
        if live.backfilling { return String(localized: "Pulling history off the strap") }
        guard let at = live.lastSyncedAt else { return String(localized: "Not synced yet") }
        return String(localized: "Synced \(relativeAgo(at))")
    }
}
#endif
