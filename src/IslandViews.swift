// The island itself: one surface that morphs between three states.
//
//   compact  — sits in the menu bar. Live activities sit in two "wings"
//              either side of the (real or virtual) notch.
//   peek     — grows a little to say something (new song, a device, a
//              notice), then settles back without being asked.
//   expanded — the full card, with tabs for each activity.

import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct IslandRoot: View {
    var body: some View {
        IslandView()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .environment(\.colorScheme, .dark)
    }
}

struct IslandView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let model = IslandModel.shared
        let mode = model.displayMode
        let size = model.targetSize
        // Grow the compact surface through its frame. Scaling the shared parent
        // leaves stale clipping on the expanded header after the hover spring.
        let hoverScale: CGFloat = model.hovering && mode == .compact && !Motion.reduceMotion ? 1.08 : 1
        let shape = IslandShape(flare: model.flare, radius: model.cornerRadius,
                                neckWidth: model.geometry.baseWidth)
        let anim = Motion.pick(mode == .compact ? Motion.shrink : Motion.grow)

        ZStack(alignment: .top) {
            switch mode {
            case .compact:
                CompactContent().scaleEffect(hoverScale, anchor: .top).transition(.opacity.animation(.easeOut(duration: 0.12)))
            case .peek: PeekContent().transition(.materialize)
            case .expanded: ExpandedContent().transition(.identity)
            }
        }
        .frame(width: size.width * hoverScale, height: size.height * hoverScale, alignment: .top)
        .background { surface(shape, mode: mode) }
        .clipShape(shape)
        .overlay { rim(shape, mode: mode) }
        // Shadow the silhouette instead of rasterizing the entire animated view hierarchy.
        .background {
            shape.fill(.black.opacity(shadowOpacity(mode)))
                .blur(radius: model.dropTargeted ? 9 : 14)
                .offset(y: model.dropTargeted ? 5 : (mode == .compact ? 3 : 9))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .offset(x: model.nudge)
        // Clip the animated surface too, so it never sweeps across the menu labels.
        .clipShape(MenuBarCutout(width: model.geometry.baseWidth, height: 0))
        .padding(.top, model.topInset)
        .contentShape(shape)
        .onTapGesture { if mode != .expanded { IslandController.shared?.expand(pinned: true) } }
        .onDrop(of: DroppedFiles.types, delegate: IslandDropDelegate())
        .animation(anim, value: size)
        .animation(anim, value: mode)
        .animation(anim, value: model.topInset)
        .animation(Motion.pick(.spring(response: 0.18, dampingFraction: 0.68)), value: model.hovering)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("MyNotch island"))
    }

    private func shadowOpacity(_ mode: IslandMode) -> Double {
        if IslandModel.shared.dropTargeted { return 0.24 }
        if mode != .compact { return 0.42 }
        return IslandModel.shared.style == .floating ? 0.28 : 0
    }

    @ViewBuilder private func surface(_ shape: IslandShape, mode: IslandMode) -> some View {
        let style = IslandModel.shared.style
        if style == .notch || (style == .glass && mode == .compact) || reduceTransparency {
            shape.fill(Color.black)
        } else {
            ZStack(alignment: .top) {
                BlackGlass(shape: shape, density: mode == .compact ? 0.78 : 0.66)
                // In the glass style the top stays black so it melts into the notch.
                if style == .glass {
                    LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: IslandModel.shared.geometry.barHeight + 18)
                }
            }
        }
    }

    @ViewBuilder private func rim(_ shape: IslandShape, mode: IslandMode) -> some View {
        let style = IslandModel.shared.style
        if IslandModel.shared.dropTargeted {
            shape.stroke(Color.white.opacity(0.14), lineWidth: 0.7)
        } else if style == .notch {
            shape.stroke(Color.white.opacity(mode == .compact ? 0 : 0.07), lineWidth: 0.5)
        } else if !(style == .glass && mode == .compact) {
            shape.stroke(LinearGradient(colors: [Color.white.opacity(style == .glass ? 0.04 : 0.28), Color.white.opacity(0.1), Color.white.opacity(0.03)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8)
        }
    }
}

private struct MenuBarCutout: Shape {
    let width: CGFloat
    let height: CGFloat
    func path(in rect: CGRect) -> Path {
        // Allow shadows outside the card except in the actual menu bar.
        let bounds = rect.insetBy(dx: -60, dy: -60)
        guard height > 0 else { return Path(bounds) }
        var p = Path()
        p.addRect(CGRect(x: rect.midX - width / 2, y: rect.minY, width: width, height: height))
        p.addRect(CGRect(x: bounds.minX, y: rect.minY + height, width: bounds.width, height: max(0, bounds.maxY - rect.minY - height)))
        return p
    }
}

// MARK: - Compact

struct CompactContent: View {
    var body: some View {
        let model = IslandModel.shared
        let kind = model.compactKind
        let wing = model.wing(for: kind)
        HStack(spacing: 0) {
            HStack(spacing: 0) { leading(kind); Spacer(minLength: 0) }
                .padding(.leading, 10).frame(width: wing)
            center(kind).frame(width: model.geometry.baseWidth)
            HStack(spacing: 0) { Spacer(minLength: 0); trailing(kind) }
                .padding(.trailing, 10).frame(width: wing)
        }
        .padding(.horizontal, model.flare)
        .frame(height: model.targetSize.height)
        .foregroundStyle(Ink.primary)
        .clipped()
        .animation(Motion.pick(Motion.morph), value: kind)
    }

    private var pop: AnyTransition { .scale(scale: 0.4).combined(with: .opacity) }

    @ViewBuilder private func leading(_ kind: CompactKind) -> some View {
        let media = MediaModel.shared
        switch kind {
        case .media:
            // The cover says what's playing; the app icon stands in when there's no real artwork.
            if let art = media.artwork, !media.artworkIsIcon {
                ArtworkView(image: art, size: 18, radius: 4.5, badge: false).transition(pop)
            } else {
                AppIconView(icon: media.appIcon, fallback: media.artwork, size: 17).transition(pop)
            }
        case .hud:
            Image(systemName: hudSymbol, variableValue: IslandModel.shared.hud == .volume ? IslandModel.shared.hudValue : nil).font(.system(size: 12, weight: .semibold))
                .contentTransition(.symbolEffect(.replace)).frame(width: 20).transition(pop)
        case .timer:
            ProgressRing(progress: Activities.shared.progress, tint: Ink.focus, lineWidth: 2.4).frame(width: 14, height: 14).transition(pop)
        case .activity:
            if let a = LiveCenter.shared.activities.first {
                Image(systemName: a.symbol).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.focus).transition(pop)
            }
        case .alarm:
            Image(systemName: "alarm.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.alarm)
                .symbolEffect(.pulse, options: .repeating)
        case .drop:
            DropCompactLeading().transition(pop)
        case .meeting:
            Image(systemName: "calendar").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(CalendarModel.shared.color).transition(pop)
        case .task:
            Image(systemName: "circle").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.focus)
        case .shelf:
            Image(systemName: "tray.full.fill").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.secondary)
        case .privacy:
            if IslandModel.shared.geometry.hasNotch {
                Image(systemName: "eye.slash.fill").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Ink.tertiary)
            }
        case .idle:
            EmptyView()
        }
    }

    @ViewBuilder private func trailing(_ kind: CompactKind) -> some View {
        let model = IslandModel.shared
        switch kind {
        case .media:
            Waveform(playing: MediaModel.shared.playing, color: MediaModel.shared.accent).frame(width: 16, height: 12).transition(pop)
        case .hud:
            if model.hud == .battery {
                Text("\(Int((model.hudValue * 100).rounded()))%").font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(model.hudCharging ? Ink.focus : Ink.primary)
            } else {
                HUDBar(value: model.hudValue).frame(width: 34, height: 4)
            }
        case .timer:
            Text(Activities.shared.completed ? L("Done") : Activities.shared.timerText)
                .font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(Activities.shared.paused > 0 ? Ink.secondary : Ink.focus)
                .contentTransition(.numericText(countsDown: true))
        case .activity:
            if let a = LiveCenter.shared.activities.first {
                Text(a.shortValue).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit().lineLimit(1)
                    .foregroundStyle(Ink.focus).contentTransition(.numericText())
            }
        case .alarm:
            Waveform(playing: true, color: Ink.alarm, bars: 3).frame(width: 14, height: 12)
        case .task:
            if model.geometry.hasNotch {
                Text(Activities.shared.task).font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(Ink.secondary)
            } else {
                Button { withAnimation(Motion.smooth) { Activities.shared.taskPinned = false } } label: {
                    Image(systemName: "checkmark").font(.system(size: 9.5, weight: .bold))
                }.buttonStyle(IconButtonStyle(size: 18)).help(L("Done"))
            }
        case .drop:
            DropCompactTrailing().transition(pop)
        case .meeting:
            Text(CalendarModel.shared.minutesAway.map { $0 == 0 ? L("Now") : "\($0)m" } ?? "").font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(Ink.secondary).contentTransition(.numericText(countsDown: true))
        case .shelf:
            Text("\(Activities.shared.files.count)").font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(Ink.secondary)
        case .idle, .privacy:
            EmptyView()
        }
    }

    @ViewBuilder private func center(_ kind: CompactKind) -> some View {
        let model = IslandModel.shared
        if model.geometry.hasNotch {
            Color.clear
        } else {
            switch kind {
            case .privacy:
                Image(systemName: "eye.slash.fill").font(.system(size: 10, weight: .semibold)).foregroundStyle(Ink.tertiary)
            case .task:
                Text(Activities.shared.task).font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(Ink.primary).padding(.horizontal, 4)
            case .meeting:
                Text(CalendarModel.shared.title ?? "").font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(Ink.primary).padding(.horizontal, 4)
            case .idle where P.idleClock:
                TimelineView(.everyMinute) { ctx in
                    Text(ctx.date, format: .dateTime.hour().minute()).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(Ink.secondary)
                }
            default:
                Color.clear
            }
        }
    }

    private var hudSymbol: String {
        let model = IslandModel.shared
        switch model.hud {
        case .volume:
            if SystemModel.shared.muted || model.hudValue < 0.001 { return "speaker.slash.fill" }
            return "speaker.wave.3.fill"
        case .brightness: return model.hudValue < 0.5 ? "sun.min.fill" : "sun.max.fill"
        case .battery: return model.hudCharging ? "bolt.fill" : SystemModel.shared.batterySymbol
        case .none: return "circle"
        }
    }
}

struct HUDBar: View {
    var value: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.2))
                Capsule().fill(Color.white).frame(width: max(4, geo.size.width * max(0, min(1, value))))
            }
        }
        .animation(.interactiveSpring(response: 0.18, dampingFraction: 0.86), value: value)
        .accessibilityLabel((NotchLanguage.spanish ? "Nivel \(Int(value * 100)) por ciento" : "Level \(Int(value * 100)) percent"))
    }
}

// MARK: - Peek

struct PeekContent: View {
    var body: some View {
        let model = IslandModel.shared
        VStack(spacing: 0) {
            if model.style != .floating { Color.clear.frame(height: model.panelStart) }
            Group {
                if model.peek == .privacy { PrivacyPeekRow() }
                else if let notice = LiveCenter.shared.visible { NoticeRow(notice: notice) }
                else if model.peek == .device { DevicePeekRow() }
                else if model.peek == .activity, let a = LiveCenter.shared.activities.first { ActivityRow(activity: a, compact: true) }
                else if model.peek == .shelf { ShelfPeekRow() }
                else if model.peek == .drop { DropPeekRow() }
                else { TrackPeekRow() }
            }
            .padding(.horizontal, Space.xl + model.flare)
            .frame(height: 60)
        }
        .foregroundStyle(Ink.primary)
    }
}

private struct TrackPeekRow: View {
    var body: some View {
        let media = MediaModel.shared
        HStack(spacing: Space.m) {
            ArtworkView(image: media.artwork, appIcon: media.appIcon, size: 38, radius: 9, badge: false, glow: true)
            VStack(alignment: .leading, spacing: 1) {
                Text(media.displayTitle).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(media.displayArtist).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Waveform(playing: media.playing, color: media.accent).frame(width: 20, height: 16)
        }
    }
}

private struct NoticeRow: View {
    let notice: LiveNotice
    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: notice.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(notice.tint)
                .frame(width: 36, height: 36).background(Circle().fill(notice.tint.opacity(0.18)))
            VStack(alignment: .leading, spacing: 1) {
                Text(notice.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(notice.detail).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            if notice.kind == "alarm" {
                Button(L("Stop")) { LiveCenter.shared.stopAlarm() }.buttonStyle(ChipButtonStyle(prominent: true, tint: Ink.alarm))
            }
        }
    }
}

private struct PrivacyPeekRow: View {
    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: "eye.slash.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.primary)
                .frame(width: 36, height: 36).background(Circle().fill(Ink.fill))
            VStack(alignment: .leading, spacing: 1) {
                Text(Activities.shared.privacy ? L("Privacy on") : L("Privacy off")).font(.system(size: 13, weight: .semibold))
                Text(PrivacyGuard.shared.reason.map { (NotchLanguage.spanish ? "\($0) · títulos y notas ocultos" : "\($0) · titles and notes hidden") } ?? L("Titles and notes hidden"))
                    .font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer()
        }
    }
}

private struct ShelfPeekRow: View {
    var body: some View {
        let files = Activities.shared.files
        HStack(spacing: Space.m) {
            if let last = files.last { FileIcon(url: last, size: 32) }
            VStack(alignment: .leading, spacing: 1) {
                Text(L("Added to Shelf")).font(.system(size: 13, weight: .semibold))
                Text(files.last?.lastPathComponent ?? "").font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer()
        }
    }
}

struct ActivityRow: View {
    let activity: LiveActivity
    var compact = false
    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: activity.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.focus)
                .frame(width: 36, height: 36).background(Circle().fill(Ink.focus.opacity(0.16)))
                .overlay(alignment: .bottomTrailing) {
                    if activity.source == .iphone {
                        Image(systemName: "iphone").font(.system(size: 8, weight: .bold)).foregroundStyle(Ink.primary)
                            .frame(width: 15, height: 15).background(Circle().fill(Color(white: 0.2))).offset(x: 3, y: 3)
                    }
                }
            VStack(alignment: .leading, spacing: 1) {
                Text(activity.app).font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.tertiary).lineLimit(1)
                Text(activity.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                if !activity.detail.isEmpty && !compact {
                    Text(activity.detail).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let p = activity.progress {
                ProgressRing(progress: p, tint: Ink.focus, lineWidth: 3).frame(width: 24, height: 24)
            } else {
                Text(activity.shortValue).font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Ink.focus)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { if activity.source == .iphone { IPhoneActivityBridge.shared.openIPhoneMirroring() } }
    }
}

// MARK: - Expanded

struct ExpandedContent: View {
    var body: some View {
        let model = IslandModel.shared
        VStack(spacing: 0) {
            // Give the controls their final layout even while the enclosing shape opens.
            IslandHeader()
                .frame(width: model.expandedWidth - 2 * model.cardInset,
                       height: model.style == .floating ? 44 : (model.headerInBar ? model.expandedTop : 36))
                .padding(.top, model.style == .floating || model.headerInBar ? 0 : model.panelStart)
                .zIndex(1)
            ZStack {
                if model.dropTargeted && P.drop {
                    DragTargets().transition(.materialize)
                } else {
                card(model.tab)
                    .id(model.tab)
                    .transition(.asymmetric(
                        insertion: .move(edge: model.tabForward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: model.tabForward ? .leading : .trailing).combined(with: .opacity)))
                }
            }
            .frame(height: model.expandedContentHeight)
            .padding(.top, Space.cardTop)
            .clipped()
            .transition(.materialize)
            TipLine()
            Spacer(minLength: 0)
        }
        .frame(width: model.expandedWidth - 2 * model.cardInset)
        .frame(height: model.targetSize.height, alignment: .top)
        .foregroundStyle(Ink.primary)
    }

    @ViewBuilder private func card(_ tab: IslandTab) -> some View {
        if Activities.shared.privacy && [.today, .recent, .spaces].contains(tab) {
            PrivateCard()
        } else {
            switch tab {
            case .media: MediaCard()
            case .today: TodayCard()
            case .focus: FocusCard()
            case .spaces: SpacesCard()
            case .shelf: ShelfCard()
            case .drop: DropCard()
            case .recent: RecentCard()
            case .devices: DevicesCard().onAppear { BluetoothEngine.shared.start() }
            case .help: Help.Card()
            }
        }
    }
}

struct IslandHeader: View {
    var body: some View {
        let model = IslandModel.shared
        // A single coordinate space for every action during the opening spring.
        // Reserve the entire trailing group before measuring the selected title.
        HStack(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                TabBar(showTitle: !model.compact).fixedSize()
                TabBar(showTitle: false).fixedSize()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            actions(model).fixedSize().layoutPriority(2)
        }
        .frame(width: model.expandedWidth - 2 * model.cardInset)
    }

    private func actions(_ model: IslandModel) -> some View {
        HStack(spacing: 2) {
            StatusButton(selected: model.tab == .devices)
                .fixedSize()
            Button { AppDelegate.shared?.openSettings(pane: .face) } label: {
                Image(systemName: "faceid").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help("Glance").accessibilityLabel("Glance")
            Button { NoteWindow.shared.show() } label: {
                Image(systemName: "square.and.pencil").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help(L("Open a note (⌃⌥N)")).accessibilityLabel(L("Open a note"))
            Button { withAnimation(Motion.snappy) { model.pinned.toggle() } } label: {
                Image(systemName: model.pinned ? "pin.fill" : "pin").font(.system(size: 12, weight: .semibold))
                    .rotationEffect(.degrees(model.pinned ? 0 : 40))
                    .foregroundStyle(model.pinned ? Ink.primary : Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help(model.pinned ? L("Unpin") : L("Keep open"))
            Button { model.select(model.tab == .help ? model.relevantTab : .help) } label: {
                Image(systemName: "questionmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(model.tab == .help ? Ink.primary : Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help(L("Shortcuts and gestures")).accessibilityLabel(L("Shortcuts and gestures"))
            Button { AppDelegate.shared?.openSettings() } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.secondary)
            }
            .buttonStyle(IconButtonStyle(size: 26))
            .help(L("MyNotch Settings"))
        }
    }
}

/// A segmented tab bar. The selected tab grows to show its name.
private struct TabBar: View {
    let showTitle: Bool
    @Namespace private var ns
    var body: some View {
        let model = IslandModel.shared
        HStack(spacing: 2) {
            ForEach(IslandTab.bar) { tab in
                TabPill(tab: tab, selected: model.tab == tab, namespace: ns, showTitle: showTitle)
            }
        }
        .padding(3)
        .background(Capsule().fill(Ink.well))
        .overlay(Capsule().strokeBorder(Ink.hairline, lineWidth: 0.5).allowsHitTesting(false))
    }
}

private struct TabPill: View {
    let tab: IslandTab
    let selected: Bool
    let namespace: Namespace.ID
    @State private var hover = false
    /// The open tab says its name, except in the compact size, where there isn't room.
    let showTitle: Bool
    private var named: Bool { selected && showTitle }
    var body: some View {
        Button { IslandModel.shared.select(tab) } label: {
            HStack(spacing: 5) {
                Image(systemName: tab.symbol).symbolRenderingMode(tab == .focus ? .monochrome : .hierarchical).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(selected ? Ink.solai : (hover ? Ink.primary : Ink.secondary))
                if named {
                    Text(tab.title).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize()
                        .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                }
            }
            .foregroundStyle(selected || hover ? Ink.primary : Ink.secondary)
            .padding(.horizontal, named ? 9 : 0)
            .frame(minWidth: 26, minHeight: 24)
            .background {
                if selected {
                    Capsule()
                        .fill(LinearGradient(colors: [Ink.solai.opacity(0.19), Ink.fillHover], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Capsule().strokeBorder(Ink.solai.opacity(0.22), lineWidth: 0.5))
                        .matchedGeometryEffect(id: "tab", in: namespace)
                }
                else if hover { Capsule().fill(Ink.fill) }
            }
            .overlay(alignment: .topTrailing) { if badge { Circle().fill(badgeColor).frame(width: 5, height: 5).offset(x: -1, y: 2) } }
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleStyle())
        .overlay(alignment: .bottom) {
            // The name appears straight away, so nobody has to guess what an icon means.
            if hover, !named {
                Text(tab.title).font(.system(size: 11, weight: .semibold)).fixedSize().foregroundStyle(.black)
                    .padding(.horizontal, 8).frame(height: 19).background(Capsule().fill(.white.opacity(0.94)))
                    .offset(y: 23).allowsHitTesting(false).transition(.opacity.combined(with: .offset(y: -3)))
            }
        }
        .zIndex(hover ? 1 : 0)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.14), value: hover)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
    private var badge: Bool {
        guard !selected else { return false }
        switch tab {
        case .focus: return Activities.shared.hasTimer
        case .shelf: return !Activities.shared.files.isEmpty
        case .today: return LiveCenter.shared.alarmRinging || !LiveCenter.shared.activities.isEmpty || LiveCenter.shared.alarmDate != nil
        case .media: return MediaModel.shared.playing
        default: return false
        }
    }
    private var badgeColor: Color {
        switch tab {
        case .today: return LiveCenter.shared.alarmRinging ? Ink.alarm : Ink.focus
        case .media: return MediaModel.shared.accent
        default: return Ink.focus
        }
    }
}

/// Battery and connected headphones; opens the Devices card.
private struct StatusButton: View {
    let selected: Bool
    @State private var hover = false
    var body: some View {
        let sys = SystemModel.shared
        let audio = DevicesModel.shared.connectedAudio
        Button { IslandModel.shared.select(selected ? .media : .devices) } label: {
            HStack(spacing: 6) {
                if let audio {
                    Image(systemName: audio.symbol).font(.system(size: 11, weight: .semibold))
                        .help(audio.name + (audio.lowest.map { " · \($0)%" } ?? ""))
                }
                if let battery = sys.battery {
                    let tint: Color? = battery.level <= 20 && !battery.plugged ? .red : (battery.plugged ? Ink.focus : nil)
                    Text("\(battery.level)%").monospacedDigit().lineLimit(1).fixedSize()
                        .foregroundStyle(audio == nil ? (selected ? Ink.primary : Ink.secondary) : tint ?? (selected ? Ink.primary : Ink.secondary))
                    Image(systemName: sys.batterySymbol).font(.system(size: 12)).symbolRenderingMode(.hierarchical).foregroundStyle(tint ?? Ink.secondary)
                } else if audio == nil {
                    Image(systemName: "desktopcomputer").font(.system(size: 12))
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(selected ? Ink.primary : Ink.secondary)
            .padding(.horizontal, 9).frame(minWidth: 68, minHeight: 30)
            .background(Capsule().fill(selected ? Ink.selected : (hover ? Ink.fillHover : Ink.well)))
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleStyle())
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.14), value: hover)
        .help(L("Devices and battery"))
        .accessibilityLabel(L("Devices and battery"))
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}

// MARK: - Shared pieces

struct AppIconView: View {
    var icon: NSImage?
    var fallback: NSImage?
    var size: CGFloat
    var body: some View {
        Group {
            if let icon { Image(nsImage: icon).resizable().interpolation(.high) }
            else if let fallback { Image(nsImage: fallback).resizable().scaledToFill().clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)) }
            else { Image(systemName: "music.note").font(.system(size: size * 0.6, weight: .semibold)).foregroundStyle(Ink.secondary) }
        }
        .frame(width: size, height: size)
    }
}

struct ArtworkView: View {
    var image: NSImage?
    var appIcon: NSImage?
    var size: CGFloat
    var radius: CGFloat = 12
    var badge = true
    var glow = false
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            art
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5))
                .background {
                    // The artwork's own colours bleed softly behind it, like Apple Music.
                    if glow, let image {
                        Image(nsImage: image).resizable().scaledToFill().frame(width: size, height: size)
                            .blur(radius: size * 0.32).opacity(0.55).offset(y: size * 0.08)
                    }
                }
            if badge, image != nil, let appIcon {
                Image(nsImage: appIcon).resizable().interpolation(.high)
                    .frame(width: size * 0.36, height: size * 0.36)
                    .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
                    .offset(x: size * 0.1, y: size * 0.1)
            }
        }
    }

    @ViewBuilder private var art: some View {
        if let image {
            Image(nsImage: image).resizable().interpolation(.high).scaledToFill()
        } else {
            ZStack {
                LinearGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let appIcon { Image(nsImage: appIcon).resizable().frame(width: size * 0.55, height: size * 0.55) }
                else { Image(systemName: "music.note").font(.system(size: size * 0.36, weight: .semibold)).foregroundStyle(Ink.tertiary) }
            }
        }
    }
}

struct FileIcon: View {
    /// Reading an icon from disk on every redraw is slow, so each is read once.
    @MainActor private static let cache: NSCache<NSString, NSImage> = { let c = NSCache<NSString, NSImage>(); c.countLimit = 200; return c }()
    @MainActor private static func icon(_ url: URL) -> NSImage {
        let key = url.path as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let image = NSWorkspace.shared.icon(forFile: url.path)
        if FileManager.default.fileExists(atPath: url.path) { cache.setObject(image, forKey: key) }
        return image
    }
    let url: URL
    var size: CGFloat
    var body: some View {
        Image(nsImage: Self.icon(url)).resizable().interpolation(.high).frame(width: size, height: size)
    }
}

struct PrivateCard: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "eye.slash.fill").font(.system(size: 20)).foregroundStyle(Ink.tertiary)
            Text(PrivacyGuard.shared.reason.map { (NotchLanguage.spanish ? "Oculto durante \($0.lowercased())" : "Hidden during \($0.lowercased())") } ?? L("Hidden while Privacy is on")).font(.system(size: 13, weight: .semibold))
            Button(L("Show")) { PrivacyGuard.shared.manualToggle(); withAnimation(Motion.smooth) { Activities.shared.privacy = false } }.buttonStyle(ChipButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EmptyCard: View {
    var symbol: String
    var title: String
    var detail: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        HStack(spacing: Space.l) {
            Image(systemName: symbol).font(.system(size: 22, weight: .medium)).foregroundStyle(Ink.secondary)
                .frame(width: 52, height: 52).background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Ink.fill))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if let actionTitle, let action { Button(actionTitle, action: action).buttonStyle(ChipButtonStyle()) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
