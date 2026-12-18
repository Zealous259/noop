import Foundation

// MARK: - Every setting, its page and its words
//
// The dial design's settings pages take their titles and explanations from here, and so does the search, so
// what you can find and what is on the page cannot drift apart. Each explanation is NOOP's own.

/// One page of settings.
enum DialSettingsPage: String, CaseIterable, Hashable {
    case profile, units, look, notify, connection, trackers, scoring, alarms, automations, power, backup, sources, shortcuts, tests, about

    var title: String {
        switch self {
        case .profile: return String(localized: "Profile")
        case .units: return String(localized: "Units")
        case .look: return String(localized: "Look")
        case .notify: return String(localized: "Lock Screen")
        case .connection: return String(localized: "Connection and name")
        case .trackers: return String(localized: "Trackers")
        case .scoring: return String(localized: "HRV, sleep and baseline")
        case .alarms: return String(localized: "Alarms")
        case .automations: return String(localized: "Automations and buzzes")
        case .power: return String(localized: "Power saving")
        case .backup: return String(localized: "Backup")
        case .sources: return String(localized: "Import and sources")
        case .shortcuts: return String(localized: "Siri and Shortcuts")
        case .tests: return String(localized: "Test Centre")
        case .about: return String(localized: "About")
        }
    }

    var icon: String {
        switch self {
        case .profile: return "person"
        case .units: return "ruler"
        case .look: return "circle.lefthalf.filled"
        case .notify: return "bell"
        case .connection: return "dot.radiowaves.left.and.right"
        case .trackers: return "slider.horizontal.3"
        case .scoring: return "waveform.path.ecg"
        case .alarms: return "alarm"
        case .automations: return "wand.and.stars"
        case .power: return "battery.25percent"
        case .backup: return "icloud.and.arrow.up"
        case .sources: return "square.and.arrow.down"
        case .shortcuts: return "mic"
        case .tests: return "stethoscope"
        case .about: return "info.circle"
        }
    }

    /// Other words people look for a page by.
    var words: String {
        switch self {
        case .profile: return "age height weight sex you"
        case .units: return "kg lb miles km fahrenheit celsius metric imperial"
        case .look: return "appearance dark light mode theme colour"
        case .notify: return "notifications live activity dynamic island"
        case .connection: return "strap pair bluetooth name log"
        case .trackers: return "water coach journal"
        case .alarms: return "wake up morning"
        case .automations: return "haptics vibration buzz shortcut"
        case .backup: return "export restore icloud save"
        case .sources: return "import whoop oura fitbit garmin csv"
        case .tests: return "bug report debug sleep steps battery hrv"
        case .about: return "version update help"
        default: return ""
        }
    }
}

enum DialSetting: String, CaseIterable, Hashable {
    // Profile
    case avatar, dob, sex, weight, height, waist, hrmax, zones, zone0, zone1, zone2, zone3, zone4, daycycle,
         ticks, stepsEstimate
    // Units
    case units, distance, temp, skintemp, effort, banister
    // Look
    case theme, language, clock, icon, autohide, quiet, trendstyle, sleepchart, chartcolours, preset, accent,
         accenthex, sky, skycards, clear, clearby, liquid, background, bgshow, bgscale, bgremove
    // Lock Screen
    case livehr, livelift, livesync
    // Connection and name
    case rescan, disconnect, strapname, copyLog, saveLog, syncawake
    // Trackers
    case hydration, autodetect, journal, awake, guided, coach
    // HRV, sleep and baseline
    case hrvall, hrvnight, hrvwindow, sleepv2, wake, recalibrate, spo2est, ouraday
    // Alarms
    case alarm, alarmAt, alarmDays, checkAlarm, winddown, usualwake, perday, wake0, wake1, wake2, wake3,
         wake4, wake5, wake6
    // Automations and buzzes
    case wrist, tap, tapshortcut, testTap, hbreathe, hinterval, hlive, hworkout, offshortcut, onshortcut,
         zonecoach, stresscheck, nudge, quiethours, resonance, sit, sitfor, sitagain, sitbuzz, sithours,
         sitfrom, sitto, illness, cycleshow, cycle, rhythm, openRhythm, lowbattery, runtime, target
    // Power saving
    case power, powerat, pausehrv, lowrefresh
    // Backup
    case folder, ownFolder, autobackup, keep, backupNow, restore, exportAll, importAll, exportCSV
    // Import and sources
    case importWhoop, importApple, importBand, bandData, importWearable, importFood, importLifting,
         importActivity, removeApple, castphone, caststrap
    // Siri and Shortcuts
    case dropfile
    // Test Centre
    case report, logexport, logtime, logkeep, logNow, logClear, rawCSV, motion, refillSkin, polar, probes,
         cast2, r22, ecg, trace, onset, mask, ouraUser, ouraFeatures, ppg, swc
    // About
    case whatsNew, howNoop, howScores, watchOnly, storage, diagnostics, checkNow, projectHome, updates

    var page: DialSettingsPage {
        switch self {
        case .avatar, .dob, .sex, .weight, .height, .waist, .hrmax, .zones, .zone0, .zone1, .zone2, .zone3,
             .zone4, .daycycle, .ticks, .stepsEstimate:
            return .profile
        case .units, .distance, .temp, .skintemp, .effort, .banister:
            return .units
        case .theme, .language, .clock, .icon, .autohide, .quiet, .trendstyle, .sleepchart, .chartcolours,
             .preset, .accent, .accenthex, .sky, .skycards, .clear, .clearby, .liquid, .background, .bgshow,
             .bgscale, .bgremove:
            return .look
        case .livehr, .livelift, .livesync:
            return .notify
        case .rescan, .disconnect, .strapname, .copyLog, .saveLog, .syncawake:
            return .connection
        case .hydration, .autodetect, .journal, .awake, .guided, .coach:
            return .trackers
        case .hrvall, .hrvnight, .hrvwindow, .sleepv2, .wake, .recalibrate, .spo2est, .ouraday:
            return .scoring
        case .alarm, .alarmAt, .alarmDays, .checkAlarm, .winddown, .usualwake, .perday, .wake0, .wake1,
             .wake2, .wake3, .wake4, .wake5, .wake6:
            return .alarms
        case .wrist, .tap, .tapshortcut, .testTap, .hbreathe, .hinterval, .hlive, .hworkout, .offshortcut,
             .onshortcut, .zonecoach, .stresscheck, .nudge, .quiethours, .resonance, .sit, .sitfor,
             .sitagain, .sitbuzz, .sithours, .sitfrom, .sitto, .illness, .cycleshow, .cycle, .rhythm,
             .openRhythm, .lowbattery, .runtime, .target:
            return .automations
        case .power, .powerat, .pausehrv, .lowrefresh:
            return .power
        case .folder, .ownFolder, .autobackup, .keep, .backupNow, .restore, .exportAll, .importAll,
             .exportCSV:
            return .backup
        case .importWhoop, .importApple, .importBand, .bandData, .importWearable, .importFood,
             .importLifting, .importActivity, .removeApple, .castphone, .caststrap:
            return .sources
        case .dropfile:
            return .shortcuts
        case .report, .logexport, .logtime, .logkeep, .logNow, .logClear, .rawCSV, .motion, .refillSkin,
             .polar, .probes, .cast2, .r22, .ecg, .trace, .onset, .mask, .ouraUser, .ouraFeatures, .ppg,
             .swc:
            return .tests
        case .whatsNew, .howNoop, .howScores, .watchOnly, .storage, .diagnostics, .checkNow, .projectHome,
             .updates:
            return .about
        }
    }

    var title: String {
        switch self {
        case .avatar: return String(localized: "Photo")
        case .dob: return String(localized: "Date of birth")
        case .sex: return String(localized: "Sex")
        case .weight: return String(localized: "Weight")
        case .height: return String(localized: "Height")
        case .waist: return String(localized: "Waist, optional")
        case .hrmax: return String(localized: "Max heart rate")
        case .zones: return String(localized: "Custom heart rate zones")
        case .zone0: return String(localized: "Zone 1 starts")
        case .zone1: return String(localized: "Zone 2 starts")
        case .zone2: return String(localized: "Zone 3 starts")
        case .zone3: return String(localized: "Zone 4 starts")
        case .zone4: return String(localized: "Zone 5 starts")
        case .daycycle: return String(localized: "Day starts")
        case .ticks: return String(localized: "Step calibration")
        case .stepsEstimate: return String(localized: "Steps estimate")
        case .units: return String(localized: "Body measurements")
        case .distance: return String(localized: "Distance and pace")
        case .temp: return String(localized: "Temperature")
        case .skintemp: return String(localized: "Skin temperature")
        case .effort: return String(localized: "Effort scale")
        case .banister: return String(localized: "Exponential Effort")
        case .theme: return String(localized: "Theme")
        case .language: return String(localized: "Language")
        case .clock: return String(localized: "Clock")
        case .icon: return String(localized: "App icon")
        case .autohide: return String(localized: "Hide the tab bar when scrolling")
        case .quiet: return String(localized: "Reduce motion in NOOP")
        case .trendstyle: return String(localized: "Trend charts")
        case .sleepchart: return String(localized: "Sleep chart")
        case .chartcolours: return String(localized: "Chart colours")
        case .preset: return String(localized: "Preset")
        case .accent: return String(localized: "Accent")
        case .accenthex: return String(localized: "Custom colour")
        case .sky: return String(localized: "Day-cycle background")
        case .skycards: return String(localized: "Sky behind cards")
        case .clear: return String(localized: "Transparent cards")
        case .clearby: return String(localized: "Card transparency")
        case .liquid: return String(localized: "Liquid Today")
        case .background: return String(localized: "Background photo")
        case .bgshow: return String(localized: "Show the photo")
        case .bgscale: return String(localized: "Scaling")
        case .bgremove: return String(localized: "Remove the photo")
        case .livehr: return String(localized: "Live heart rate")
        case .livelift: return String(localized: "Lift Log session")
        case .livesync: return String(localized: "Strap sync")
        case .rescan: return String(localized: "Re-scan")
        case .disconnect: return String(localized: "Disconnect")
        case .strapname: return String(localized: "Strap name")
        case .copyLog: return String(localized: "Copy the strap log")
        case .saveLog: return String(localized: "Save the strap log")
        case .syncawake: return String(localized: "Keep screen on while syncing")
        case .hydration: return String(localized: "Hydration")
        case .autodetect: return String(localized: "Auto-detect workouts")
        case .journal: return String(localized: "Journal reminder")
        case .awake: return String(localized: "Keep screen on during a workout")
        case .guided: return String(localized: "Guided sessions")
        case .coach: return String(localized: "AI Coach")
        case .hrvall: return String(localized: "Continuous HRV")
        case .hrvnight: return String(localized: "Overnight only")
        case .hrvwindow: return String(localized: "HRV window")
        case .sleepv2: return String(localized: "Sleep staging V2")
        case .wake: return String(localized: "Motion-aware waking")
        case .recalibrate: return String(localized: "Recalibrate the baseline")
        case .spo2est: return String(localized: "Strap estimate")
        case .ouraday: return String(localized: "All-day heart rate")
        case .alarm: return String(localized: "Wake me with a buzz")
        case .alarmAt: return String(localized: "Wake at")
        case .alarmDays: return String(localized: "Days")
        case .checkAlarm: return String(localized: "Check what the strap has stored")
        case .winddown: return String(localized: "Remind me to wind down")
        case .usualwake: return String(localized: "Usual wake time")
        case .perday: return String(localized: "Different time per day")
        case .wake0: return String(localized: "Mon")
        case .wake1: return String(localized: "Tue")
        case .wake2: return String(localized: "Wed")
        case .wake3: return String(localized: "Thu")
        case .wake4: return String(localized: "Fri")
        case .wake5: return String(localized: "Sat")
        case .wake6: return String(localized: "Sun")
        case .wrist: return String(localized: "Wrist alerts")
        case .tap: return String(localized: "When I double-tap")
        case .tapshortcut: return String(localized: "Shortcut")
        case .testTap: return String(localized: "Test it")
        case .hbreathe: return String(localized: "Breathing pacer")
        case .hinterval: return String(localized: "Interval timer")
        case .hlive: return String(localized: "Guided session cues")
        case .hworkout: return String(localized: "Workout start and end")
        case .offshortcut: return String(localized: "Taken off")
        case .onshortcut: return String(localized: "Put back on")
        case .zonecoach: return String(localized: "Heart rate zones")
        case .stresscheck: return String(localized: "Stress check-ins")
        case .nudge: return String(localized: "Nudge on its own")
        case .quiethours: return String(localized: "Quiet hours")
        case .resonance: return String(localized: "My resonance pace")
        case .sit: return String(localized: "Inactivity reminder")
        case .sitfor: return String(localized: "Sitting for")
        case .sitagain: return String(localized: "Again every")
        case .sitbuzz: return String(localized: "Buzz strength")
        case .sithours: return String(localized: "Only in active hours")
        case .sitfrom: return String(localized: "From")
        case .sitto: return String(localized: "To")
        case .illness: return String(localized: "Early illness signs")
        case .cycleshow: return String(localized: "Show cycle awareness")
        case .cycle: return String(localized: "Cycle awareness")
        case .rhythm: return String(localized: "Rhythm picture, experimental")
        case .openRhythm: return String(localized: "Open Rhythm")
        case .lowbattery: return String(localized: "Strap battery low or full")
        case .runtime: return String(localized: "About a day left")
        case .target: return String(localized: "Effort target reached")
        case .power: return String(localized: "Power saving")
        case .powerat: return String(localized: "Starts at")
        case .pausehrv: return String(localized: "Pause HRV capture")
        case .lowrefresh: return String(localized: "Sync every hour")
        case .folder: return String(localized: "Choose a folder")
        case .ownFolder: return String(localized: "Use NOOP's own folder")
        case .autobackup: return String(localized: "Back up every day")
        case .keep: return String(localized: "Keep the last")
        case .backupNow: return String(localized: "Back up now")
        case .restore: return String(localized: "Restore from a backup")
        case .exportAll: return String(localized: "Export everything")
        case .importAll: return String(localized: "Import a backup")
        case .exportCSV: return String(localized: "Export as CSV")
        case .importWhoop: return String(localized: "WHOOP export")
        case .importApple: return String(localized: "Apple Health export")
        case .importBand: return String(localized: "Mi Band")
        case .bandData: return String(localized: "Mi Band data")
        case .importWearable: return String(localized: "Oura, Fitbit, Garmin")
        case .importFood: return String(localized: "Food")
        case .importLifting: return String(localized: "Lifting log")
        case .importActivity: return String(localized: "One workout file")
        case .removeApple: return String(localized: "Remove Apple Health data")
        case .castphone: return String(localized: "From this phone")
        case .caststrap: return String(localized: "From the strap")
        case .dropfile: return String(localized: "Export for Shortcuts")
        case .report: return String(localized: "Report a bug with my log")
        case .logexport: return String(localized: "Save the strap log every day")
        case .logtime: return String(localized: "Time of day")
        case .logkeep: return String(localized: "Keep the last")
        case .logNow: return String(localized: "Save one now")
        case .logClear: return String(localized: "Clear saved logs")
        case .rawCSV: return String(localized: "Export raw sensor data")
        case .motion: return String(localized: "Motion recordings")
        case .refillSkin: return String(localized: "Refill skin temperatures")
        case .polar: return String(localized: "Polar debug log")
        case .probes: return String(localized: "Protocol probes")
        case .cast2: return String(localized: "Broadcast heart rate")
        case .r22: return String(localized: "Old R22 flags")
        case .ecg: return String(localized: "ECG raw data")
        case .trace: return String(localized: "Record the protocol")
        case .onset: return String(localized: "Oura onset keying")
        case .mask: return String(localized: "Oura notification mask")
        case .ouraUser: return String(localized: "Oura user info")
        case .ouraFeatures: return String(localized: "Oura ring features")
        case .ppg: return String(localized: "Fill gaps from the light sensor")
        case .swc: return String(localized: "HRV readiness")
        case .whatsNew: return String(localized: "What’s new")
        case .howNoop: return String(localized: "How NOOP works")
        case .howScores: return String(localized: "How your scores work")
        case .watchOnly: return String(localized: "With just an Apple Watch")
        case .storage: return String(localized: "Storage")
        case .diagnostics: return String(localized: "Diagnostics")
        case .checkNow: return String(localized: "Check now")
        case .projectHome: return String(localized: "Project home and source")
        case .updates: return String(localized: "Check once a day")
        }
    }

    /// What it does. The page shows the first sentence, and the rest on demand.
    var note: String? {
        switch self {
        case .avatar:
            return String(localized: "Optional. Add a photo for your avatar. It stays on this iPhone and is never uploaded.")
        case .waist:
            return String(localized: "Optional: VO₂max builds from about 4 nights of heart rate; a waist makes it more accurate. The Fitness Age itself doesn't need it. Measure around your middle, at the navel.")
        case .zones:
            return String(localized: "Set the BPM where each zone begins. Turn off to restore the default percentage-of-max zones.")
        case .daycycle:
            return String(localized: "Default. Steps and in-progress Effort restart at the beginning of detected main sleep. Naps do not start a new day; missing sleep falls back to local midnight.")
        case .ticks:
            return String(localized: "Counter ticks per step. Leave at 1.0 unless your steps run high. On a WHOOP 5/MG they can run very high (10× or more), so this goes up to 30. Walk a known 1,000 steps and divide NOOP's count by the real count to get your value.")
        case .stepsEstimate:
            return String(localized: "For a WHOOP 4.0, which sends no step count: NOOP estimates steps from motion, calibrated to your phone. Tap to see how close it is and adjust it.")
        case .banister:
            return String(localized: "Scores Effort on an exponential intensity curve (Banister TRIMP) instead of the default heart-rate zones (Edwards). The default earns nothing below half of your heart-rate reserve, so an hour of lifting, where hard sets average out against the rests, can score close to zero. The exponential curve has no floor and weights short, hard efforts far more heavily. Re-scores your history, and both scales reach the same maximum. Off by default.")
        case .language:
            return String(localized: "Language changes take effect after you reopen NOOP.")
        case .quiet:
            return String(localized: "Holds the liquid gauges, the sky and the tilt response still, and turns off the motion sensor that drives them. Saves battery. Low Power Mode and the system Reduce Motion setting already do this.")
        case .sky:
            return String(localized: "Shows a soft sunrise, day, dusk and night scene behind the Today screen. Turn it off for a plain dark canvas. Your cards stay exactly as readable.")
        case .skycards:
            return String(localized: "Extends the sky behind the whole Today screen, so lowering Card transparency lets it show through every card. Needs the day-cycle background on.")
        case .clear:
            return String(localized: "Let the background show through every card. Tune how much just below.")
        case .clearby:
            return String(localized: "How see-through the cards (Heart Rate, Key Metrics, Recovery Vitals, …) are. Left = solid, right = clear.")
        case .liquid:
            return String(localized: "A redesigned Today screen in the new liquid language: the scores as living liquid, a time-of-day sky, and a calmer layout. Same numbers, new look.")
        case .background:
            return String(localized: "Optional. Use your own photo behind every tab, in place of the day-cycle sky. It stays on this iPhone and is never uploaded. Pair it with Transparent cards above to let it show through.")
        case .livehr:
            return String(localized: "While the strap is connected.")
        case .livelift:
            return String(localized: "Your set, rest and heart rate, and the Lock Screen light-up on a double-tap.")
        case .livesync:
            return String(localized: "Progress while NOOP pulls history from the strap.")
        case .strapname:
            return String(localized: "Changes the Bluetooth name your WHOOP 4.0 advertises (what you see when pairing). The strap reboots to apply, so the new name appears the next time it connects. WHOOP 4.0 only.")
        case .copyLog:
            return String(localized: "Grab this when you report a bug. It tells me what the app saw. (The full live log is also on the Live screen.)")
        case .syncawake:
            return String(localized: "Holds the screen awake while NOOP pulls stored history from your strap, so you can watch a long sync finish without the phone locking. Only applies while a sync is running and NOOP is open. The screen sleeps normally the rest of the time. It uses a bit more battery while the screen stays on.")
        case .hydration:
            return String(localized: "Adds a fluid log and an effort-adjusted daily goal. Log a sip, cup or bottle to fill your progress ring. Data stays on this device. Also imports water from Apple Health when connected and allowed to read water data. Drinks logged in NOOP are not written to Apple Health.")
        case .autodetect:
            return String(localized: "After a sync, NOOP looks over your recent heart rate for a sustained, raised stretch that looks like exercise and offers to save it. It only ever suggests. Nothing is saved until you tap Save, and you can dismiss any suggestion. Turning this off stops future suggestions but keeps your existing workout history. Deliberately conservative, so the odd workout may be missed. On this iPhone only. Skips sessions that overlap a saved or imported workout, including workouts from Apple Health.")
        case .journal:
            return String(localized: "Show a Today card reminding you to log your journal")
        case .awake:
            return String(localized: "Holds the screen awake while you're recording a workout, so your live heart rate stays visible without the device dimming. Only applies during a recording. The screen sleeps normally the rest of the time. Leaving it on does use a bit more battery, and means your unlocked screen stays visible for the whole workout, so flip it off if that's a concern.")
        case .guided:
            return String(localized: "A one-tap guarded workout: the strap watches your heart rate against a band gated on today's Charge, and only ever buzzes to correct course. Silence means you're on track.")
        case .hrvall:
            return String(localized: "Keeps the detailed beat-to-beat heart-rate stream running all day and night, not just while a live screen is open, so NOOP captures much more for overnight HRV, recovery and sleep. Uses more battery: your strap streams heart rate continuously while connected.")
        case .hrvnight:
            return String(localized: "Runs the continuous HRV stream only during your quiet hours window (22:00 to 07:00 by default), roughly halving the battery cost. Daytime Stress readings will be sparser. Note: continuous background HRV capture (including daytime naps) is paused outside this window. For on-demand daytime HRV readings (including naps), use the \"Take an HRV reading\" button on the Live screen.")
        case .hrvwindow:
            return String(localized: "Whole night is NOOP's default measure; Deep sleep pools HRV over slow-wave sleep only, reading lower and matching WHOOP. Switching re-scores your recent nights over the new window and takes effect right away once you have a few nights of data.")
        case .sleepv2:
            return String(localized: "A transparent cardiorespiratory recipe that recovers deep and REM better than the older V1 staging, and is now the default. It only changes how already-detected nights are split into stages (detection and scores are unchanged); turn it off to fall back to V1. Takes effect on the next nights staged.")
        case .wake:
            return String(localized: "Reviews each scored wake block for real evidence of getting up (walking cadence, a change in body position) instead of just a heart-rate rise. A wake block with no locomotion and a stable posture, a hot night, a brief turn-over, is folded back into light sleep; a real get-up is left alone. Self-checks how much motion detail your strap actually recorded and stays off on a night that's too sparse to trust (older WHOOP 4.0 firmware, mainly). Off by default; takes effect on the next nights staged.")
        case .recalibrate:
            return String(localized: "Restarts the roughly 4-night build-up for Charge and your HRV baseline from tonight. Use it if a bad first week set your baseline off. Your history stays.")
        case .spo2est:
            return String(localized: "Surfaces a device-conditional, unverified SpO₂ estimate in the Blood Oxygen tile when no calibrated reading exists.")
        case .ouraday:
            return String(localized: "Oura ring only. Keeps your ring measuring heart rate through the day, standing it down only for your night. A WHOOP strap is not affected.")
        case .alarm:
            return String(localized: "Arms the strap to buzz at your wake time, even if NOOP is closed. Sends the exact alarm command the official app sends, confirmed buzzing on a real WHOOP 4.0 (community wire capture + on-device test, #535). Keep a backup alarm for anything you truly can't miss.")
        case .checkAlarm:
            return String(localized: "The answer from the strap appears in your strap log and debug export, with the raw bytes it replied with.")
        case .winddown:
            return String(localized: "A calm evening reminder, timed from your wake time and usual sleep need. It's a suggestion, not an alarm.")
        case .usualwake:
            return String(localized: "This time does not wake you. It only decides when the evening reminder fires.")
        case .perday:
            return String(localized: "Set a wake time for specific days (a lie-in at the weekend, say). These times move your strap alarm AND the evening reminder on those days.")
        case .wrist:
            return String(localized: "The master switch for every wrist buzz (inactivity, stress, alerts). Off keeps the strap quiet no matter what else is on.")
        case .tap:
            return String(localized: "Double-tap the strap to trigger an action on this iPhone. (The strap exposes a single double-tap gesture.)")
        case .hbreathe:
            return String(localized: "Buzz each inhale and exhale during a breathing or resonance session.")
        case .hinterval:
            return String(localized: "Buzz on each interval change.")
        case .hlive:
            return String(localized: "Coaching buzzes during a live workout session.")
        case .hworkout:
            return String(localized: "A buzz confirms a workout starting and saving.")
        case .offshortcut:
            return String(localized: "Presence automation: set a Focus, pause media, set away…")
        case .onshortcut:
            return String(localized: "Reverse the above when you return.")
        case .zonecoach:
            return String(localized: "Buzz when you hit your top zone (ease off) and again when you recover. Uses your max HR from Settings.")
        case .stresscheck:
            return String(localized: "When a fresh, non-exercise HRV dip is detected while you're still, NOOP offers a one-minute guided breath: a single confirming buzz and a dismissible card. Never an alarm, never a diagnosis.")
        case .nudge:
            return String(localized: "Let the check-in fire on its own. Off keeps it manual: you start a breath from Breathe yourself.")
        case .quiethours:
            return String(localized: "Suppress auto-nudges overnight (10pm-7am).")
        case .resonance:
            return String(localized: "Breathe at the pace your last “find my pace” sweep locked in, if you have one. Otherwise a calm 5.5 breaths/min.")
        case .sit:
            return String(localized: "A gentle wrist buzz when you've been sitting too long, a nudge to get up and move. Inferred from the strap's motion on each history sync, so it lags real time by a sync or two.")
        case .sitfor:
            return String(localized: "Minutes seated before the first nudge.")
        case .sitagain:
            return String(localized: "If you're still seated, buzz again this often.")
        case .sithours:
            return String(localized: "Only nudge during your active hours.")
        case .illness:
            return String(localized: "Needs at least 14 days of history. When two or more signals drift together you get a banner on the dashboard and a notification, at most once a day.")
        case .cycleshow:
            return String(localized: "Shows the cycle-awareness card on Today and in Health. Turn off to hide it entirely, a private choice, never based on your age. You can turn it back on here any time.")
        case .cycle:
            return String(localized: "Reads a coarse menstrual-cycle phase from your nightly skin temperature, entirely on this iPhone. Awareness only: not contraception, not a fertility predictor, not a medical service. The card appears in Health.")
        case .rhythm:
            return String(localized: "An experimental picture of your beat-to-beat heart timing. Not an ECG and not a diagnosis. You'll read and accept an experimental note before it shows anything.")
        case .lowbattery:
            return String(localized: "A reminder to recharge before bed when the strap drops to 15%, and a heads-up when it reaches 100%, each at most once per charge cycle.")
        case .runtime:
            return String(localized: "An early \"recharge tonight\" heads-up when the strap has about a day of estimated runtime left, at most once per discharge cycle. Turn off to keep only the 15% warning.")
        case .target:
            return String(localized: "A once-a-day nudge when your Effort reaches the low end of today's optimal strain range, worked out from your recovery.")
        case .power:
            return String(localized: "Slows background strap-sync (every 45 min instead of 15) while your strap's battery is low. No data loss, the strap banks everything, so sync just batches into larger, less frequent pulls.")
        case .pausehrv:
            return String(localized: "While your strap's battery is low, stop the always-on background HRV stream, the biggest continuous drain on the strap. A Live screen still shows heart rate, and it re-arms automatically once the strap is charged.")
        case .lowrefresh:
            return String(localized: "Sync in the background every hour instead of every 15 minutes, whatever the strap's charge, fewer reconnections is the biggest saving on a WHOOP 4.0. Nothing is lost: the strap banks everything and hands it over in larger batches. Pull to sync still runs straight away, and live heart rate is untouched.")
        case .folder:
            return String(localized: "Tip: choose a folder in iCloud Drive and your backups sync to all your Apple devices automatically, no account setup needed.")
        case .ownFolder:
            return String(localized: "Backups go inside NOOP. Open the Files app, then On My iPhone, then NOOP, then Backups to see them.")
        case .autobackup:
            return String(localized: "Backs up to your folder about once a day. On this platform it runs when you next open NOOP.")
        case .keep:
            return String(localized: "Older backups beyond this many are pruned, oldest first (≈ that many days). If data ever corrupts, restore the newest.")
        case .restore:
            return String(localized: "Replace this device's data with one of the backups in your folder. This overwrites current data, so back up first if you're unsure.")
        case .exportAll:
            return String(localized: "Move all your NOOP data to another machine. Export saves everything (history, sleeps, workouts, settings) to a single file you can copy across; import replaces this iPhone's data with a backup.")
        case .importAll:
            return String(localized: "Importing overwrites everything currently on this iPhone. Your old data is kept in a side file just in case. NOOP needs a relaunch for an import to take effect. Export CSV writes a WHOOP-format zip of your days, sleeps, workouts and journal that re-imports into NOOP on Mac, iPhone, or Android. On-device computed rows are marked APPROXIMATE in its Source column; the full backup stays the lossless restore path.")
        case .importWhoop:
            return String(localized: "Import your full WHOOP history (recovery, strain, sleep, workouts) from a data export (.zip). Works for WHOOP 4.0, 5.0 and MG. Get one at app.whoop.com → Data Management.")
        case .importApple:
            return String(localized: "Import an Apple Health export (Health app → profile → Export All Health Data → export.zip). 7 years of HR, HRV, sleep, SpO₂, steps and more, streamed locally. Large exports take a minute or two.")
        case .importBand:
            return String(localized: "Import your Mi Band history (steps, heart rate, resting HR, sleep stages, SpO₂, stress and sleep score) straight from the Mi Fitness app. On your iPhone: Files → On My iPhone → Mi Fitness, long-press the folder → Compress, then choose the .zip here. Fully offline; no Xiaomi account or Bluetooth needed. Smart Band 8/9/10.")
        case .importWearable:
            return String(localized: "Import your own data export from Oura, Fitbit or Garmin: sleep, resting heart rate, HRV, steps and more, where the export has them. Download it from the brand's app (Oura: Account → Export Data; Fitbit: Google Takeout; Garmin: Export Your Data), then choose the file here. Fully offline; nothing leaves this iPhone. Each brand's own readiness or sleep score is kept for reference only. Your scores stay yours.")
        case .importFood:
            return String(localized: "Import daily nutrition totals from a Cronometer or MacroFactor CSV export: calories in, protein, carbs, fat (and weight if present). Other trackers work too if the file has a date column and daily totals.")
        case .importLifting:
            return String(localized: "Import your strength-training history from a Hevy CSV export or a Liftosaur JSON export. Each workout becomes a Strength session with a training-volume estimate (weight × reps). It's a volume figure, not a measured strain. It never changes your Effort.")
        case .importActivity:
            return String(localized: "Import a single exported workout file from any brand (Garmin, Coros, Suunto, Wahoo, Polar, Strava, Apple) straight off your device. GPS route, distance, heart rate and calories come in where the file has them. Fully offline; nothing leaves this iPhone.")
        case .castphone:
            return String(localized: "Acts as a standard Bluetooth heart-rate strap. Pair NOOP from your treadmill, bike or app to see your strap's heart rate there. It runs while this page is open.")
        case .caststrap:
            return String(localized: "Broadcasts the strap's own live heart rate over Bluetooth.")
        case .dropfile:
            return String(localized: "When this is on, NOOP rewrites a plain-text file (On My iPhone › NOOP › noop_sync.txt) each time you leave the app: one line per 15 minutes of heart rate, HRV and steps, read straight from your strap. Pair it with the Siri Shortcut that reads the file and logs everything into Apple Health (no HealthKit entitlement needed), so it works on sideloaded installs. The setup guide and the pre-built Shortcut live in the project wiki on GitHub.")
        case .report:
            return String(localized: "Builds a redacted .zip, shows you exactly what it contains, then opens a prefilled GitHub issue. You attach the file on the next screen.")
        case .logexport:
            return String(localized: "On iPhone this is best-effort (iOS decides when background tasks run). Everything stays on this iPhone.")
        case .logkeep:
            return String(localized: "Older scheduled exports beyond this many are pruned automatically, oldest first.")
        case .rawCSV:
            return String(localized: "Dumps the last 24 hours of decoded per-sample sensor streams (heart rate, R-R, motion, steps, SpO₂, skin temperature, respiration, events) to a single CSV. All on this iPhone, nothing uploaded. Share it to help prototype and test sleep, activity and strength algorithms.")
        case .motion:
            return String(localized: "Record, review, export, and delete bounded 100 Hz motion sessions. Normal sync is unchanged.")
        case .refillSkin:
            return String(localized: "Re-derives the absolute °C for nights the 21-night rescore window never reaches, using the same funnel as the scoring pass. Fill-only: it never overwrites a measured value. Watch the strap log for the result.")
        case .polar:
            return String(localized: "Writes the Polar model NOOP recognised to the strap log each time it connects.")
        case .probes:
            return String(localized: "Sends experimental protocol queries and records replies in the strap log. Also enables the experimental 5/MG strap alarm.")
        case .cast2:
            return String(localized: "Writes the reversible 5/MG advertising flag for Garmin, Zwift, and compatible gym equipment.")
        case .r22:
            return String(localized: "The strap accepts these writes, but NOOP has not observed them enabling a separate live stream. This is not the Raw Data Collector.")
        case .ecg:
            return String(localized: "MG-only protocol instrumentation, not a medical ECG feature.")
        case .trace:
            return String(localized: "Records frames that already arrive. It does not start sensors and can create large files. Use the export section below to save the trace with its strap log.")
        case .onset:
            return String(localized: "Keys each Oura sleep night on its stable 0x49 onset and suppresses duplicate re-serves at the source, instead of the shipped end-anchored persist (#1284). Off by default, a hardware-validation toggle. Watch the strap log for “onset-key(#1284)” lines.")
        case .mask:
            return String(localized: "Sends the official app's SetNotification mask (1c 01 ff) instead of NOOP's 3f at the next connect. The ring packs ~10 packets per notification for the official app and one for NOOP (9× slower drains); this is the first candidate switch. Off by default; the next connect after turning it off is back on 3f. Watch the strap log for “-> notify_all(ff)” and compare notification sizes in the raw capture.")
        case .ouraUser:
            return String(localized: "Writes one 0x20 user-info field to the ring and logs what comes back. The ring reports 0x5c as firmware defaults (40 y, 75 kg, sex unset, 176 cm) even though your Oura app profile is correct, and the Oura app never writes it. Whether 0x20 lands in 0x5c is UNKNOWN, and so is the value encoding: try 175 for cm, then 1750 for mm. Age has no setter, only date-of-birth, whose 9-byte layout is unknown, so it is raw hex only. Tested only on Gen 3 so far, Gen 5 validation is open.")
        case .ouraFeatures:
            return String(localized: "Enables or disables SpO2, real-steps, exercise HR, or the CVA PPG sampler directly via SetFeatureMode, then re-reads the feature's status. Unvalidated on NOOP's own hardware (OURA_PROTOCOL.md §7.5), a third-party report is what these buttons exist to test. Daytime HR and resting HR are deliberately not offered here: daytime HR has its own dedicated live-HR path, and resting HR has no app-level toggle at all.")
        case .ppg:
            return String(localized: "When NOOP reconstructs heart rate from the WHOOP 5/MG v26 optical waveform (the seconds the strap stored no HR), refine the autocorrelation peak with a parabolic sub-lag fit so the estimate is not quantized to roughly 16 bpm steps near a high HR. It only fills seconds the strap never reported; it never overrides a stored HR. 5/MG only, off by default.")
        case .swc:
            return String(localized: "A read-only Plews/Altini smallest-worthwhile-change reading of your nightly HRV: it shows whether your 7-night HRV baseline sits above, inside, or below your personal normal band. It changes nothing else - the Charge ring is identical whether this is on or off. This is rough / early testing, not yet validated against varying real data (n=1).")
        case .howNoop:
            return String(localized: "Sleep sorting, scores, recording, and where your numbers come from.")
        case .howScores:
            return String(localized: "Charge, Effort and Rest (and how they differ from WHOOP).")
        case .watchOnly:
            return String(localized: "Use NOOP with just an Apple Watch. What it's great at, and where it's lighter than a strap.")
        case .storage:
            return String(localized: "Where NOOP's on-device space is going, and a one-tap clean-up.")
        case .diagnostics:
            return String(localized: "Device, iOS build, Data Protection and sideload status, for bug reports.")
        case .checkNow:
            return String(localized: "Checks the project's home (GitHub) for the latest version when you tap. Nothing else is sent.")
        case .projectHome:
            return String(localized: "GitHub: code, releases, issues and the wiki.")
        case .updates:
            return String(localized: "Once a day, NOOP asks GitHub for the latest version number and puts a note in Updates if there's a newer one. Nothing about you is sent, and it never installs anything.")
        default: return nil
        }
    }

    /// Other words people look for a setting by.
    var words: String {
        switch self {
        case .theme: return "dark light mode"
        case .hydration: return "water drink"
        case .temp: return "fahrenheit celsius"
        case .units: return "kg lb cm"
        case .distance: return "km miles"
        case .effort: return "strain scale"
        case .clock: return "24 hour"
        case .updates: return "version"
        default: return ""
        }
    }
}

/// Words that belong to a card or a page rather than to one setting.
enum DialBlurb {
    static var profile: String { String(localized: "These power your heart-rate zones, calorie estimates and recovery baselines. Keep them accurate.") }
    static var units: String { String(localized: "Choose body measurements and exercise distance separately. Your data is always stored the same way; these settings only change its display.") }
    static var notify: String { String(localized: "Shown on the Lock Screen and in the Dynamic Island. A switch only hides one: NOOP still measures and records everything.") }
    static var connection: String { String(localized: "NOOP pairs directly with your WHOOP over Bluetooth: no WHOOP app, no cloud.") }
    static var trackers: String { String(localized: "Optional trackers, off by default. Turn them on to add their cards. Everything stays on this iPhone.") }
    static var alarms: String { String(localized: "The wake-alarm above buzzes your wrist from the strap's own firmware. It can't sound a loud alarm. We also schedule a backup notification at your wake time, but a sideloaded app can't sound a guaranteed wake on this device (that needs a critical-alert permission this build doesn't have), so Focus or silent mode can still mute it. Keep your phone's built-in Clock alarm as your real backup. NOOP's phone-based smart wake (light-sleep detection) is available on the Android app.") }
    static var buzzes: String { String(localized: "Choose which in-session cues buzz your wrist during a breathing session, timer, or workout.") }
    static var power: String { String(localized: "The strap keeps banking data on its own, so nothing is lost, NOOP just talks to it less often to help it last until you can charge it.") }
    static var archive: String { String(localized: "This is a plain, unencrypted archive, anyone who gets the file can open it with any zip tool. Store it somewhere you trust.") }
    static var sources: String { String(localized: "Everything stays on this iPhone. Bring your history in once, then it's yours.") }
    static var shortcuts: String { String(localized: "Strap data into Apple Health without HealthKit, for sideloaded installs.") }
    static var ready: String { String(localized: "Sync your strap, buzz it or mark a moment from Siri, Spotlight, the Shortcuts app, or a Back-Tap / automation. No setup needed.") }
    static var build: String { String(localized: "Wire NOOP's actions into a Back-Tap, a focus automation, or a longer Shortcut. For example, double-tap the back of your iPhone to buzz the strap.") }
    static var tests: String { String(localized: "Each test logs extra detail for one part of the app while you wear the strap, then bundles it for a bug report.") }
    static var experiments: String { String(localized: "Developer tools for unmapped protocol features. None of these are required for normal WHOOP 5/MG recording, history sync, or the bounded Raw Data Collector.") }
    static var precision: String { String(localized: "Research-grade alternatives / precision tweaks. Opt-in, off by default, non-clinical.") }
    static var standalone: String { String(localized: "A standalone companion for your WHOOP. Everything stays on this device: your history, your live stream, your numbers. Nothing is uploaded. NOOP is an independent, experimental project, not the WHOOP app.") }
    static var medical: String { String(localized: "NOOP is not a medical device. It is for informational and personal-insight purposes only and is not intended to diagnose, treat, cure or prevent any condition. Talk to a clinician for medical advice.") }
}

// MARK: - Finding one

extension DialSettingsPage {
    struct Hit: Hashable {
        let page: DialSettingsPage
        /// Nil when the page itself is what was asked for.
        let setting: DialSetting?
    }

    /// Pages by name first, then settings by name, then settings whose explanation mentions it. `without`
    /// leaves out what this strap has no use for.
    static func find(_ text: String, without: Set<DialSetting> = []) -> [Hit] {
        let words = text.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard let first = words.first else { return [] }
        func hit(_ s: String) -> Bool { let s = s.lowercased(); return words.allSatisfy { s.contains($0) } }
        let pages = allCases.filter { hit($0.title + " " + $0.words) }.map { Hit(page: $0, setting: nil) }
        let settings = DialSetting.allCases.filter { !without.contains($0) }
        let named = settings.filter { hit($0.title + " " + $0.words) }
        // Names that begin with what was typed come first; the order is otherwise the pages' own.
        let starts = named.filter { $0.title.lowercased().hasPrefix(first) }, rest = named.filter { !$0.title.lowercased().hasPrefix(first) }
        let told = settings.filter { !named.contains($0) && hit($0.note ?? "") }
        return Array((pages + (starts + rest + told).map { Hit(page: $0.page, setting: $0) }).prefix(14))
    }
}
