// Settings window, laid out like System Settings: a sidebar of panes, each a
// grouped form.

import AppKit
import SwiftUI
import ServiceManagement

enum SettingsPane: String, CaseIterable, Identifiable {
    case general, island, media, today, devices, drop, clipboard, notes, privacy, lockScreen, face, about
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: return "General"
        case .island: return L("Island")
        case .media: return L("Now Playing")
        case .today: return L("Today & Alerts")
        case .devices: return L("Devices")
        case .drop: return L("Drop")
        case .clipboard: return L("Clipboard & Undo")
        case .notes: return L("Notes")
        case .privacy: return L("Privacy")
        case .lockScreen: return L("Lock Screen")
        case .face: return "Glance"
        case .about: return L("About")
        }
    }
    var symbol: String {
        switch self {
        case .general: return "gearshape.fill"
        case .island: return "capsule.fill"
        case .media: return "play.fill"
        case .today: return "calendar"
        case .devices: return "headphones"
        case .drop: return "paperplane.fill"
        case .clipboard: return "doc.on.clipboard.fill"
        case .notes: return "square.and.pencil"
        case .privacy: return "hand.raised.fill"
        case .lockScreen: return "lock.fill"
        case .face: return "person.crop.square"
        case .about: return "info.circle.fill"
        }
    }
    var tint: Color {
        switch self {
        case .general: return .gray
        case .island: return Color(white: 0.15)
        case .media: return .pink
        case .today: return .red
        case .devices: return .blue
        case .drop: return .cyan
        case .clipboard: return .orange
        case .notes: return .yellow
        case .privacy: return .indigo
        case .lockScreen: return .purple
        case .face: return .teal
        case .about: return .gray
        }
    }
}

struct SettingsRoot: View {
    static var initialPane: SettingsPane = .general
    @State private var pane: SettingsPane? = SettingsRoot.initialPane
    var body: some View {
        NavigationSplitView {
            List(selection: $pane) {
                Section { ForEach([SettingsPane.general, .island]) { row($0) } }
                Section { ForEach([SettingsPane.media, .today, .devices, .drop, .clipboard, .notes]) { row($0) } }
                Section {
                    row(.privacy)
                    row(.lockScreen)
                    row(.face)
                    row(.about)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(230)
        } detail: {
            Group {
                switch pane ?? .general {
                case .general: GeneralPane()
                case .island: IslandPane()
                case .media: MediaPane()
                case .today: TodayPane()
                case .devices: DevicesPane().onAppear { BluetoothEngine.shared.start() }
                case .drop: DropPane()
                case .clipboard: ClipboardPane()
                case .notes: NotesPane()
                case .privacy: PrivacyPane()
                case .lockScreen: LockPane()
                case .face: GlancePane()
                case .about: AboutPane()
                }
            }
            .navigationTitle((pane ?? .general).title)
        }
        .frame(minWidth: 790, minHeight: 540)
    }

    private func row(_ item: SettingsPane) -> some View {
        Label {
            Text(item.title)
        } icon: {
            Image(systemName: item.symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(item.tint.gradient))
        }
        .tag(item)
    }
}

struct PaneHeader: View {
    var pane: SettingsPane
    var detail: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: pane.symbol).font(.system(size: 26, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(pane.tint.gradient))
            Text(pane.title).font(.system(size: 17, weight: .bold))
            Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
}

private struct AccessibilityRow: View {
    var reason: String
    @State private var trusted = AXIsProcessTrusted()
    var body: some View {
        LabeledContent {
            if trusted { Label(L("Allowed"), systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
            else {
                Button(L("Allow…")) {
                    _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(L("Accessibility"))
                Text(reason).font(.caption).foregroundStyle(.secondary)
            }
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in trusted = AXIsProcessTrusted() }
    }
}

// MARK: General

private struct GeneralPane: View {
    @AppStorage("notchLanguage") private var language = "system"
    @AppStorage("preferredDisplay") private var display = "automatic"
    @AppStorage("alwaysVisible") private var alwaysVisible = false
    @AppStorage("haptics") private var haptics = true
    @State private var launch = SMAppService.mainApp.status == .enabled
    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 62, height: 62)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("MyNotch").font(.system(size: 20, weight: .bold))
                        Text(L("The island for your Mac. Music, focus, files and what's next, right where you look.")).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                Picker(L("Language"), selection: $language) {
                    Text(L("System default")).tag("system")
                    Text("Español").tag("es")
                    Text("English").tag("en")
                }
                .onChange(of: language) { _, value in NotchLanguage.select(value) }
                if language != NotchLanguage.initial {
                    Text(L("Reopen MyNotch to apply the new language."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Toggle(L("Open MyNotch at login"), isOn: $launch)
                    .onChange(of: launch) { _, value in AppDelegate.shared?.syncLaunchAtLogin(value); launch = SMAppService.mainApp.status == .enabled }
                Toggle(L("Gentle trackpad feedback"), isOn: $haptics)
            }
            Section(L("Display")) {
                Picker(L("Show the island on"), selection: $display) {
                    Text(L("Automatic (built-in display)")).tag("automatic")
                    ForEach(NSScreen.screens, id: \.self) { screen in
                        Text(screen.localizedName).tag(String(IslandController.displayID(screen)))
                    }
                }
                .onChange(of: display) { _, _ in IslandController.shared?.layout() }
                Toggle(L("Stay visible over full-screen apps"), isOn: $alwaysVisible)
                    .onChange(of: alwaysVisible) { _, _ in IslandController.shared?.scheduleFullscreenCheck() }
            }
            Section(L("Keyboard")) {
                LabeledContent(L("Open or close the island")) { Text(L("⌃⌥Space")).monospaced() }
                LabeledContent(L("Clipboard history")) { Text("⌃⌥V").monospaced() }
                LabeledContent(L("Undo the last thing you closed or moved")) { Text("⌃⌥Z").monospaced() }
                LabeledContent(L("Floating note")) { Text("⌃⌥N").monospaced() }
                LabeledContent(L("Privacy mode")) { Text("⌃⌥P").monospaced() }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Island

private struct IslandPane: View {
    @AppStorage("hoverExpand") private var hover = true
    @AppStorage("idleClock") private var clock = false
    @AppStorage("trackPeek") private var peek = true
    @AppStorage("gestures") private var gestures = true
    @AppStorage("livingLight") private var light = true
    @AppStorage("livingLightPower") private var lightPower = true
    @AppStorage("livingLightWake") private var lightWake = true
    @AppStorage("livingLightMoments") private var lightMoments = true
    @AppStorage("idleMeeting") private var meeting = true
    @AppStorage("tips") private var tips = true
    @AppStorage("spacesTab") private var spaces = false
    @AppStorage("spacesDrag") private var spacesDrag = true
    @AppStorage("spacesPictures") private var spacesPictures = false
    @AppStorage("wakeStyle") private var wakeStyle = WakeStyle.silk.rawValue
    @State private var style = P.style
    @AppStorage("compactIsland") private var compact = false
    var body: some View {
        Form {
            Section(L("Style")) {
                HStack(spacing: 12) {
                    ForEach(IslandStyle.allCases) { s in
                        StyleOption(style: s, selected: style == s) {
                            style = s
                            IslandModel.shared.setStyle(s)
                            IslandController.shared?.layout()
                            IslandController.shared?.open(IslandModel.shared.tab, pinned: false)
                        }
                    }
                }
                .padding(.vertical, 6)
                Picker(L("Size when open"), selection: $compact) { Text(L("Regular")).tag(false); Text(L("Compact")).tag(true) }
                    .pickerStyle(.segmented)
                    .onChange(of: compact) { _, on in
                        withAnimation(Motion.pick(Motion.morph)) { IslandModel.shared.compact = on }
                        IslandController.shared?.open(IslandModel.shared.tab, pinned: false)
                    }
            }
            Section(L("Behaviour")) {
                Toggle(L("Open when the pointer rests on it"), isOn: $hover)
                Toggle(L("Peek when a new song starts"), isOn: $peek)
                Toggle(L("Two-finger swipes (skip songs, open, close)"), isOn: $gestures)
                Toggle(L("Show the next meeting when it's within half an hour"), isOn: $meeting)
                Toggle(L("Show a tip now and then"), isOn: $tips)
            }
            Section(L("Desktops")) {
                Toggle(L("Show my desktops in the island"), isOn: $spaces)
                    .onChange(of: spaces) { _, on in if !on, IslandModel.shared.tab == .spaces { IslandModel.shared.tab = .media }; WindowDrag.shared.sync() }
                if spaces {
                    Toggle(L("Drag a window to the notch to take it to another desktop"), isOn: $spacesDrag)
                        .onChange(of: spacesDrag) { _, _ in WindowDrag.shared.sync() }
                    Toggle(L("Show a small picture of each desktop"), isOn: $spacesPictures)
                        .onChange(of: spacesPictures) { _, on in if on, !SpacePictures.allowed { SpacePictures.ask() }; SpacesModel.shared.look() }
                    AccessibilityRow(reason: L("Lets the Desktops tab change desktop."))
                    Text(L("While this is on, MyNotch notices when you press and drag, so it can tell you're carrying a window to the notch. Off, it doesn't listen at all. Pictures need Screen Recording. They stay in memory on this Mac, and show each desktop as you last saw it."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section(L("Living light")) {
                Toggle(L("Let the screen react to your Mac"), isOn: $light)
                    .onChange(of: light) { _, on in if on { LivingLight.shared.prepare() } else { LivingLight.shared.finish() } }
                if light {
                    Toggle(L("Plugging in and unplugging"), isOn: $lightPower)
                    Toggle(L("Waking and unlocking"), isOn: $lightWake)
                    if lightWake {
                        Picker(L("Wake animation"), selection: $wakeStyle) {
                            ForEach(WakeStyle.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) }
                            Divider()
                            Text(L("Take turns")).tag("rotate")
                        }
                    }
                    Toggle(L("Headphones connecting and low battery"), isOn: $lightMoments)
                    HStack {
                        Button(L("Preview charging")) { LivingLight.shared.previewPower() }.disabled(!lightPower)
                        Button(L("Preview waking")) { LivingLight.shared.previewWake() }.disabled(!lightWake)
                    }
                }
                Text(L("Light runs from your charger into the island, and the dark clears when you come back. Charging stays out of full-screen apps. Reduce Motion swaps both for a soft glow."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Macs without a notch")) {
                Toggle(L("Show the time when nothing's happening"), isOn: $clock)
                Text(L("MyNotch draws a virtual notch in the same place, so it always feels like part of the display."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// A small live drawing of each island style.
private struct StyleOption: View {
    let style: IslandStyle
    let selected: Bool
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .top) {
                    LinearGradient(colors: [Color(red: 0.35, green: 0.42, blue: 0.75), Color(red: 0.75, green: 0.45, blue: 0.6)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Rectangle().fill(Color.white.opacity(0.25)).frame(height: 9)
                    preview
                }
                .frame(width: 150, height: 86)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(selected ? Color.accentColor : Color.primary.opacity(hover ? 0.25 : 0.1), lineWidth: selected ? 2.5 : 1))
                VStack(spacing: 1) {
                    Text(style.title).font(.system(size: 12, weight: .semibold))
                    Text(style.detail).font(.system(size: 10.5)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(width: 150)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .scaleEffect(hover && !selected ? 1.02 : 1)
        .animation(Motion.snappy, value: hover)
    }

    @ViewBuilder private var preview: some View {
        switch style {
        case .notch:
            IslandShape(flare: 3, radius: 9).fill(Color.black).frame(width: 96, height: 30)
                .overlay(alignment: .top) { HStack { Circle().fill(.pink).frame(width: 7, height: 7); Spacer(); Capsule().fill(.mint).frame(width: 9, height: 4) }.padding(.horizontal, 10).padding(.top, 4) }
        case .glass:
            IslandShape(flare: 3, radius: 12).fill(Color.black.opacity(0.45)).background(.ultraThinMaterial, in: IslandShape(flare: 3, radius: 12))
                .overlay(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .center).clipShape(IslandShape(flare: 3, radius: 12)))
                .frame(width: 110, height: 52)
        case .floating:
            Capsule().fill(Color.black.opacity(0.5)).background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6))
                .frame(width: 92, height: 14).padding(.top, 3)
                .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
        }
    }
}

// MARK: Now Playing

private struct MediaPane: View {
    @AppStorage("hudVolume") private var volume = true
    @AppStorage("hudBrightness") private var brightness = true
    @AppStorage("hudBattery") private var battery = true
    var body: some View {
        Form {
            Section { PaneHeader(pane: .media, detail: L("Works with Music, Spotify, Podcasts, browsers and most players. The island shows which app is playing.")) }
            Section(L("Show in the island")) {
                Toggle(L("Volume"), isOn: $volume)
                Toggle(L("Display brightness"), isOn: $brightness)
                Toggle(L("Charging"), isOn: $battery)
                Text(L("These appear alongside macOS's own indicators; MyNotch doesn't replace them.")).font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Connection")) {
                LabeledContent(L("Status")) { Text(MediaModel.shared.error ?? (MediaModel.shared.active ? (NotchLanguage.spanish ? "Reproduciendo desde \(MediaModel.shared.appName)" : "Playing from \(MediaModel.shared.appName)") : L("Ready"))).foregroundStyle(.secondary) }
                Button(L("Reconnect")) { MediaEngine.shared.retry() }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Today & Alerts

private struct TodayPane: View {
    @AppStorage("showCalendar") private var calendar = true
    @AppStorage("mirrorBanners") private var mirror = false
    @AppStorage("allowLocalAlerts") private var local = false
    @AppStorage("iphoneActivities") private var iphone = true
    @AppStorage("clearShelf") private var clearShelf = true
    var body: some View {
        let cal = CalendarModel.shared, live = LiveCenter.shared
        Form {
            Section { PaneHeader(pane: .today, detail: L("Your next meeting with a one-click Join, alarms, iPhone Live Activities, and alerts that matter.")) }
            Section(L("Up Next")) {
                Toggle(L("Show my next meeting"), isOn: $calendar).onChange(of: calendar) { _, _ in CalendarEngine.shared.refresh() }
                LabeledContent(L("Calendar")) { Text(cal.status).foregroundStyle(.secondary).lineLimit(2) }.onAppear { CalendarEngine.shared.refresh() }
                if calendar, let title = cal.connection.button, cal.connection != .noAccounts {
                    Button(cal.connection == .idle ? L("Connect Calendar…") : title) { CalendarEngine.shared.connect() }
                }
                LabeledContent {
                    Button(L("Add Account…")) { CalendarEngine.addAccount() }
                } label: {
                    Text(L("Use Google Calendar"))
                    Text(L("Choose Google, sign in, and leave Calendars on. Your meetings show up here by themselves.")).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section {
                Toggle(L("Show iPhone Live Activities"), isOn: $iphone)
                AccessibilityRow(reason: L("Lets MyNotch read the Live Activities macOS shows in the menu bar."))
            } header: {
                Text(L("iPhone Live Activities"))
            } footer: {
                Text(L("Rides, deliveries, scores and timers from your iPhone appear in the island when macOS shows them on this Mac (iPhone Mirroring set up). Best effort — macOS has no public API for this."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Alerts")) {
                LabeledContent(L("macOS notifications")) { Text(live.permission).foregroundStyle(.secondary).lineLimit(2) }
                Button(L("Turn On Notifications…")) { live.enableNotifications() }
                Toggle(L("Show other apps' banners in the island"), isOn: $mirror)
                if mirror { Text(live.bridgeStatus).font(.caption).foregroundStyle(.secondary) }
                Toggle(L("Allow Shortcuts to post alerts and activities"), isOn: $local)
                if local {
                    Text("mynotch://notify?title=…&body=…   ·   mynotch://activity?id=…&title=…&detail=…&progress=0.5").font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                }
                HStack {
                    Button(L("Show a sample alert")) { live.post(title: L("Your export is ready"), detail: L("A sample alert from MyNotch"), kind: "preview", notify: false) }
                    Button(L("Ring an alarm in 10 seconds")) { live.setAlarm(Date().addingTimeInterval(10)) }.disabled(live.alarmDate != nil || live.alarmRinging)
                }
            }
            Section(L("Shelf")) {
                Toggle(L("Clear the shelf after an hour"), isOn: $clearShelf)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Devices

private struct DevicesPane: View {
    @AppStorage("bluetoothCards") private var enabled = true
    var body: some View {
        let model = DevicesModel.shared
        Form {
            Section { PaneHeader(pane: .devices, detail: L("When AirPods or other Bluetooth devices connect, the island shows them with their battery. Click the battery in the island for all your devices.")) }
            Section {
                Toggle(L("Show devices when they connect"), isOn: $enabled).onChange(of: enabled) { _, v in if v { BluetoothEngine.shared.start() } }
            }
            Section(L("Connected")) {
                if model.connected.isEmpty { Text(L("Nothing connected right now.")).foregroundStyle(.secondary) }
                ForEach(model.connected) { d in
                    LabeledContent {
                        Text([d.left.map { (NotchLanguage.spanish ? "Izq. \($0) %" : "L \($0)%") }, d.right.map { (NotchLanguage.spanish ? "Der. \($0) %" : "R \($0)%") }, d.caseLevel.map { (NotchLanguage.spanish ? "Estuche \($0) %" : "Case \($0)%") }, d.single.map { "\($0)%" }].compactMap { $0 }.joined(separator: "  ·  "))
                            .foregroundStyle(.secondary).monospacedDigit()
                    } label: { Label(d.name, systemImage: d.symbol) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Clipboard

private struct ClipboardPane: View {
    @AppStorage("clipboardHistory") private var enabled = true
    @AppStorage("clipWords") private var words = true
    @AppStorage("clipLinkPreviews") private var previews = true
    @AppStorage("undoHistory") private var undo = true
    @AppStorage("historyHours") private var hours = 24.0
    var body: some View {
        Form {
            Section { PaneHeader(pane: .clipboard, detail: L("What you copied, closed and moved, ready to bring back. ⌃⌥V opens your copies. The Undo tab in the island has the rest.")) }
            Section {
                Toggle(L("Keep clipboard history"), isOn: $enabled)
                Toggle(L("Find words inside copied images"), isOn: $words).disabled(!enabled)
                Toggle(L("Preview copied links"), isOn: $previews).disabled(!enabled)
                Button(L("Open Clipboard History (⌃⌥V)")) { ClipboardController.shared.show() }
                AccessibilityRow(reason: L("Lets MyNotch paste for you. Without it, clips are copied and you press ⌘V."))
            } header: { Text(L("Copies")) } footer: {
                Text(L("When you select a copied link, MyNotch visits it to show the page or play a few quiet seconds of the video. It never signs in, keeps no cookies, and waits for your click on links that look private."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Toggle(L("Remember what I close and move"), isOn: $undo).onChange(of: undo) { _, _ in RecentsModel.shared.sync() }
            } header: { Text(L("Undo")) } footer: {
                Text(L("⌃⌥Z reopens the last app you quit, or puts back the last file you moved, renamed or trashed in Finder. It works for your Desktop, Documents, Downloads, Pictures, Music, Movies and iCloud Drive."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Picker(L("Keep for"), selection: $hours) { Text(L("24 hours")).tag(24.0); Text(L("7 days")).tag(168.0) }
                    .onChange(of: hours) { _, _ in RecentsModel.shared.prune(); ClipboardModel.shared.prune() }
                LabeledContent(L("Saved now")) { Text((NotchLanguage.spanish ? "\(ClipboardModel.shared.items.count) copias, \(RecentsModel.shared.actions.count) acciones para deshacer" : "\(ClipboardModel.shared.items.count) copies, \(RecentsModel.shared.actions.count) to undo")).foregroundStyle(.secondary) }
                Button(L("Clear Everything (Keep Pinned)"), role: .destructive) { ClipboardModel.shared.clear(keepPinned: true); RecentsModel.shared.clear() }
            } header: { Text(L("Your history")) } footer: {
                Text(L("Stored only on this Mac. Undo keeps names and places, never what's inside a file. Passwords from 1Password, Bitwarden, Passwords and anything marked private are never saved, and nothing is recorded while Privacy is on. Pinned copies stay until you delete them."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Notes

private struct NotesPane: View {
    @AppStorage("notesStart") private var start = "new"
    var body: some View {
        let m = NotesModel.shared
        Form {
            Section { PaneHeader(pane: .notes, detail: L("A small floating note you can open over anything. Type, or paste a picture.")) }
            Section {
                Button(L("Open a Note (⌃⌥N)")) { NoteWindow.shared.show() }
                Picker(L("Start with"), selection: $start) { Text(L("A new note")).tag("new"); Text(L("My last note")).tag("last") }
            } footer: {
                Text(L("If you close the note and come back within five minutes, you carry on where you were.")).font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Toggle(L("Save to Apple Notes"), isOn: Binding(get: { m.connected }, set: { $0 ? m.connect() : m.disconnect() }))
                if m.refused { Button(L("Allow in System Settings…")) { m.openPermission() } }
            } header: { Text(L("Apple Notes")) } footer: {
                Text(L("New notes go to your Notes app, and you can open your existing ones from the side panel. macOS asks once. Notes with checklists, tables, scans or sharing open in Apple Notes instead, so nothing in them is lost. Without this, notes stay in MyNotch on this Mac."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Privacy

private struct PrivacyPane: View {
    @AppStorage("autoPrivacyShare") private var share = true
    @AppStorage("autoPrivacyMirror") private var mirror = true
    @AppStorage("autoPrivacyCamera") private var camera = false
    var body: some View {
        Form {
            Section { PaneHeader(pane: .privacy, detail: L("Privacy hides song titles, notes, meetings and alerts, and pauses clipboard history. MyNotch can turn it on for you.")) }
            Section {
                LockToggle(title: L("Lock clipboard history"), place: .clips)
                LockToggle(title: L("Lock notes"), place: .notes)
            } header: { Text("Touch ID") } footer: {
                Text(L("Asks for Touch ID or your Mac's password before opening them. One yes lasts five minutes, or until your Mac locks. macOS does the check; MyNotch never sees your fingerprint or password."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Turn Privacy on automatically when")) {
                Toggle(L("My screen is being shared or watched"), isOn: $share)
                Toggle(L("I'm presenting (display mirroring)"), isOn: $mirror)
                Toggle(L("My camera is on"), isOn: $camera)
            }
            Section {
                LabeledContent(L("Right now")) {
                    Text(Activities.shared.privacy ? (PrivacyGuard.shared.reason.map { (NotchLanguage.spanish ? "Activado · \($0)" : "On · \($0)") } ?? L("On")) : L("Off")).foregroundStyle(.secondary)
                }
                Button(Activities.shared.privacy ? L("Turn Privacy Off") : L("Turn Privacy On")) {
                    PrivacyGuard.shared.manualToggle(); withAnimation { Activities.shared.privacy.toggle() }
                }
            } footer: {
                Text(L("Screen sharing is detected for macOS Screen Sharing and Zoom, Webex and Teams screen shares. Browser-based sharing may not be detected — use ⌃⌥P."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct LockToggle: View {
    let title: String, place: Unlock.Place
    @State private var on: Bool
    init(title: String, place: Unlock.Place) { self.title = title; self.place = place; _on = State(initialValue: place.on) }
    var body: some View {
        Toggle(title, isOn: Binding(get: { on }, set: { want in Unlock.shared.set(place, on: want) { on = $0 } }))
    }
}

// MARK: Lock Screen

private struct LockPane: View {
    @AppStorage("lockCards") private var enabled = true
    @AppStorage("lockTitles") private var titles = true
    var body: some View {
        Form {
            Section { PaneHeader(pane: .lockScreen, detail: L("See what's playing and control it without unlocking. When nothing is playing, you'll see your focus timer or alarm.")) }
            Section {
                Toggle(L("Show MyNotch on the lock screen"), isOn: $enabled).onChange(of: enabled) { _, _ in LockCards.shared.reconcile() }
                Toggle(L("Show song titles"), isOn: $titles).disabled(!enabled)
                LabeledContent(L("Status")) { Text(LockCards.shared.status).foregroundStyle(.secondary) }
                Button(L("Preview on the desktop")) { LockCards.shared.preview() }
            } footer: {
                Text(L("Uses a private macOS window layer, so a future update could turn it off. MyNotch never touches your password or sign-in."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: About

private struct AboutPane: View {
    @AppStorage("updateAutoCheck") private var autoCheck = true
    @AppStorage("updateAutoDownload") private var autoDownload = true
    var body: some View {
        let u = Updater.shared
        VStack(spacing: 10) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 112, height: 112)
                .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
            Text("MyNotch").font(.system(size: 28, weight: .bold))
            Text((NotchLanguage.spanish ? "Versión \(Updater.currentVersion)" : "Version \(Updater.currentVersion)")).foregroundStyle(.secondary)
            Text(L("A Mac island by Solai."))
                .font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 4)
            if Updater.configured {
                UpdateBox().padding(.top, 10)
                HStack(spacing: 16) {
                    Toggle(L("Check for updates automatically"), isOn: $autoCheck)
                    Toggle(L("Download and install them"), isOn: $autoDownload).disabled(!autoCheck)
                }
                .toggleStyle(.checkbox).font(.system(size: 12)).padding(.top, 2)
            } else {
                Link(NotchLanguage.spanish ? "Descargar la última versión" : "Download the latest version",
                     destination: URL(string: "https://mynotch.wesolai.com/descargar")!)
                    .padding(.top, 10)
            }
            HStack(spacing: 10) {
                Link(L("Media engine (BSD-3)"), destination: URL(string: "https://github.com/ungive/mediaremote-adapter")!)
                Text("·").foregroundStyle(.tertiary)
                Link("SkyLightWindow (MIT)", destination: URL(string: "https://github.com/Lakr233/SkyLightWindow")!)
            }
            .font(.system(size: 11)).padding(.top, 8)
            Spacer()
            Text(L("This Solai edition sends no usage statistics."))
                .multilineTextAlignment(.center).frame(maxWidth: 520)
                .font(.system(size: 11)).foregroundStyle(.tertiary).padding(.bottom, 16)
            let _ = u.state
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Update status with one clear action.
private struct UpdateBox: View {
    var body: some View {
        let u = Updater.shared
        HStack(spacing: 10) {
            switch u.state {
            case .checking:
                ProgressView().controlSize(.small); Text(L("Checking for updates…")).foregroundStyle(.secondary)
            case .downloading(let p):
                ProgressView(value: p).frame(width: 140); Text(L("Downloading update…")).foregroundStyle(.secondary)
            case .available(let v):
                Text((NotchLanguage.spanish ? "MyNotch \(v) disponible." : "MyNotch \(v) is available."))
                Button(L("Download")) { u.download() }
            case .ready(let v):
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text((NotchLanguage.spanish ? "MyNotch \(v) está listo." : "MyNotch \(v) is ready."))
                Button(L("Restart to Update")) { u.installAndRelaunch() }.buttonStyle(.borderedProminent)
            case .upToDate:
                Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
                Text(L("MyNotch is up to date.")).foregroundStyle(.secondary)
                Button(L("Check Again")) { u.check(userInitiated: true) }
            case .failed(let m):
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text(m).foregroundStyle(.secondary).lineLimit(2)
                Button(L("Try Again")) { u.check(userInitiated: true) }
            case .idle:
                Button(L("Check for Updates")) { u.check(userInitiated: true) }
                if let d = u.lastChecked { Text((NotchLanguage.spanish ? "Última búsqueda \(d.formatted(.relative(presentation: .named)))" : "Last checked \(d.formatted(.relative(presentation: .named)))")).foregroundStyle(.tertiary) }
            }
        }
        .font(.system(size: 12))
        .frame(height: 28)
    }
}
