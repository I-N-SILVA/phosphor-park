import AppKit
import AVFoundation
import SwiftUI

/// The Phosphor Park CRT showcase sits at the top of the library alongside the full collection.
/// Motion and audio stay quiet by default so the shelf remains calm and predictable on battery.
struct AfterHoursShelf: View {
    @Environment(PanelController.self) private var controller
    @Environment(\.panelTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var look: AfterHoursLook = .rainTerminal
    @State private var expanded = true
    @State private var showsMotion = false
    @State private var previewBatteryStill = false
    @State private var showsDesktopOverlay = false
    @State private var isAudioEnabled = false
    @State private var isWorking = false
    @State private var undo: FeaturedWallpaperUndo?
    @State private var message: String?
    @State private var targetID: String?
    @State private var namesLayout = false
    @State private var layoutName = ""
    @State private var thumbnails: [AfterHoursLook: NSImage] = [:]

    private let bezelInk = Color(red: 0.07, green: 0.09, blue: 0.13)
    private let warmPlastic = Color(red: 0.90, green: 0.86, blue: 0.78)
    private let phosphorAmber = Color(red: 0.95, green: 0.66, blue: 0.35)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar
            if expanded {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        stageMonitor(width: 248, height: 140)
                        deckColumn.frame(minWidth: 260, maxWidth: .infinity, alignment: .leading)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        stageMonitor(width: 248, height: 140)
                        deckColumn
                    }
                }
                .padding([.horizontal, .bottom], 12)
            }
            if let message {
                HStack(spacing: 6) {
                    Circle()
                        .fill(theme.accent.accent.color)
                        .frame(width: 5, height: 5)
                    Text(message).font(.panel(.caption))
                }
                .padding([.horizontal, .bottom], 12)
                .accessibilityIdentifier("after-hours-status")
            }
        }
        .padding(3)
        .foregroundStyle(theme.surface.text.color)
        .background(theme.surface.background.color, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(theme.surface.text.color.opacity(0.08), lineWidth: 1)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .onAppear { loadThumbnails() }
        .onChange(of: look) {
            showsMotion = false
            message = nil
        }
        .onChange(of: controller.presentation.isVisible) {
            if !controller.presentation.isVisible { showsMotion = false }
        }
        .alert("Save display setup", isPresented: $namesLayout) {
            TextField("Setup name", text: $layoutName)
            Button("Save") {
                let name = layoutName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                run {
                    try await controller.saveDisplayLayout(name: name)
                    message = String(localized: "Saved \(name).")
                }
            }
            .disabled(layoutName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
    }

    private var pipStatusTint: Color {
        if isPlayingMotion || isActiveOnSelectedDisplay { return theme.accent.accent.color }
        if previewBatteryStill || (controller.playbackSettings.batteryMode == .pause && controller.playbackSettings.onBatteryPower) {
            return phosphorAmber
        }
        return theme.surface.muted.color
    }

    private var headerBar: some View {
        Button {
            if reduceMotion {
                expanded.toggle()
            } else {
                withAnimation(.easeOut(duration: 0.18)) { expanded.toggle() }
            }
            if !expanded { showsMotion = false }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.surface.muted.color)
                Text(verbatim: "After Hours").font(.panel(.headline))
                Text(verbatim: "CH 01–03")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.surface.muted.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(theme.surface.text.color.opacity(0.06), in: Capsule())
                Spacer()
                HStack(spacing: 5) {
                    Image("PipTray")
                        .renderingMode(.template)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 12, height: 12)
                        .foregroundStyle(pipStatusTint)
                    Text(verbatim: "PHOSPHOR PARK")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(theme.accent.accent.color)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(expanded ? Text("Expanded") : Text("Collapsed"))
    }

    private func stageMonitor(width: CGFloat, height: CGFloat) -> some View {
        let screenShape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return VStack(spacing: 5) {
            ZStack {
                artwork
                    .frame(width: width, height: height)
                    .clipShape(screenShape)
                if showsDesktopOverlay {
                    DesktopLegibilityOverlay()
                        .clipShape(screenShape)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                CRTScanlineOverlay()
                    .clipShape(screenShape)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                screenShape
                    .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .frame(width: width, height: height)
            .overlay(alignment: .topLeading) {
                Text(verbatim: "CH \(look.channelCode) · \(look.title.uppercased())")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(warmPlastic)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .padding(7)
            }
            .overlay(alignment: .topTrailing) {
                if isActiveOnSelectedDisplay {
                    Text("ACTIVE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(theme.accent.accent.color, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .padding(7)
                }
            }
            .overlay(alignment: .bottomLeading) {
                stageStatusPill.padding(7)
            }
            .overlay(alignment: .bottomTrailing) {
                HStack(spacing: 5) {
                    if isPlayingMotion {
                        Button {
                            isAudioEnabled.toggle()
                        } label: {
                            Image(systemName: isAudioEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(isAudioEnabled ? theme.accent.accent.color : warmPlastic)
                                .frame(width: 22, height: 22)
                                .background(.black.opacity(0.72), in: Circle())
                                .overlay {
                                    Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.75)
                                }
                        }
                        .buttonStyle(.plain)
                        .help(Text("Toggle preview audio"))
                    }
                    Button {
                        if previewBatteryStill {
                            previewBatteryStill = false
                            showsMotion = true
                        } else {
                            showsMotion.toggle()
                        }
                    } label: {
                        Image(systemName: isPlayingMotion ? "pause.fill" : "play.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(warmPlastic)
                            .frame(width: 24, height: 24)
                            .background(.black.opacity(0.72), in: Circle())
                            .overlay {
                                Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.75)
                            }
                    }
                    .buttonStyle(.plain)
                    .help(Text("Preview the motion or the matching still."))
                }
                .padding(7)
            }

            telemetryBezelStrip
                .frame(width: width)
        }
        .padding(6)
        .background(bezelInk, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(theme.accent.accent.color.opacity(isPlayingMotion ? 0.45 : 0.18), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
    }

    private var telemetryBezelStrip: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let clock = context.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
            let powerCode = controller.playbackSettings.onBatteryPower ? "BATT" : "AC"
            HStack(spacing: 6) {
                Text(verbatim: "\(clock) · \(powerCode) · CH \(look.channelCode)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(warmPlastic.opacity(0.75))
                Spacer()
                Button {
                    showsDesktopOverlay.toggle()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "menubar.rectangle")
                            .font(.system(size: 8.5, weight: .semibold))
                        Text("Desktop")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    }
                    .foregroundStyle(showsDesktopOverlay ? .black : warmPlastic.opacity(0.85))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(
                        showsDesktopOverlay ? theme.accent.accent.color : .white.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .help(Text("Preview desktop icons and menu bar over this look."))
            }
            .padding(.horizontal, 4)
        }
    }

    private var isPlayingMotion: Bool {
        showsMotion && !previewBatteryStill
    }

    private var stageStatusPill: some View {
        let onBattery = previewBatteryStill
            || (controller.playbackSettings.batteryMode == .pause && controller.playbackSettings.onBatteryPower)
        let dotColor: Color = isPlayingMotion
            ? theme.accent.accent.color
            : (onBattery ? phosphorAmber : .white.opacity(0.55))
        let label: LocalizedStringKey = isPlayingMotion
            ? "LIVE"
            : (onBattery ? "ON BATTERY · STILL" : "STILL")
        return HStack(spacing: 4) {
            Circle()
                .fill(dotColor)
                .frame(width: 5, height: 5)
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(warmPlastic)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        .accessibilityHidden(true)
    }

    private var deckColumn: some View {
        VStack(alignment: .leading, spacing: 9) {
            lookDeck
            Text(look.summary)
                .font(.panel(.caption))
                .foregroundStyle(theme.surface.muted.color)
                .lineLimit(1)
            displayDesk
            deskPairingBar
            actions
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .controlSize(.small)
    }

    private var lookDeck: some View {
        HStack(spacing: 8) {
            ForEach(AfterHoursLook.allCases) { item in
                LookDeckCard(
                    item: item,
                    image: thumbnails[item],
                    isSelected: item == look,
                    isActive: selectedDisplay.map { controller.store.shownWallpaperID(on: $0) == item.id } ?? false,
                    accent: theme.accent.accent.color,
                    surfaceText: theme.surface.text.color,
                    reduceMotion: reduceMotion
                ) {
                    look = item
                }
            }
        }
    }

    @ViewBuilder private var displayDesk: some View {
        if availableDisplays.isEmpty {
            Text("No active displays")
                .font(.panel(.caption))
                .foregroundStyle(theme.surface.muted.color)
        } else {
            HStack(spacing: 6) {
                ForEach(availableDisplays) { display in
                    let isSelected = display.id == selectedDisplay
                    let hasAfterHours = AfterHoursLook.allCases.contains {
                        controller.store.shownWallpaperID(on: display.id) == $0.id
                    }
                    Button {
                        targetID = display.id
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: displaySymbol(for: display))
                                .font(.system(size: 10, weight: .medium))
                            Text(display.title)
                                .font(.panel(.caption))
                                .lineLimit(1)
                            if hasAfterHours {
                                Circle()
                                    .fill(theme.accent.accent.color)
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            isSelected ? theme.accent.accent.color.opacity(0.18) : theme.surface.text.color.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(isSelected ? theme.accent.accent.color : theme.surface.text.color.opacity(0.10), lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var deskPairingBar: some View {
        let mode = controller.playbackSettings.batteryMode
        let nextMode: BridgeBatteryMode = switch mode {
        case .pause: .reducedQuality
        case .reducedQuality: .keepRunning
        case .keepRunning: .pause
        }
        let modeLabel: LocalizedStringKey = switch mode {
        case .pause: "Rest as still"
        case .reducedQuality: "Lower motion"
        case .keepRunning: "Keep live"
        }
        return HStack(spacing: 6) {
            Text("On battery:")
                .font(.panel(.caption))
                .foregroundStyle(theme.surface.muted.color)
            Button {
                run {
                    try await controller.setBatteryMode(nextMode)
                    message = switch nextMode {
                    case .pause: String(localized: "Wallpaper playback will pause on battery.")
                    case .reducedQuality: String(localized: "Wallpaper playback will reduce quality on battery.")
                    case .keepRunning: String(localized: "Wallpaper playback will keep running on battery.")
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Circle()
                        .fill(mode == .pause ? phosphorAmber : theme.accent.accent.color)
                        .frame(width: 5, height: 5)
                    Text(modeLabel)
                        .font(.panel(.caption))
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(theme.surface.text.color.opacity(0.06), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isWorking)
            .help(Text("Cycle what happens when this Mac switches to battery."))
        }
    }

    @ViewBuilder private var artwork: some View {
        if isPlayingMotion, let video = look.resource(named: "loop.mp4") {
            AfterHoursMotionPreview(url: video, isMuted: !isAudioEnabled).id(look)
                .accessibilityHidden(true)
        } else if let stillImage = thumbnails[look] {
            Image(nsImage: stillImage).resizable().scaledToFill().accessibilityHidden(true)
        } else {
            bezelInk.accessibilityHidden(true)
        }
    }

    private var actions: some View {
        HStack(spacing: 7) {
            Button(isPlayingMotion ? "See still" : "Play preview") {
                previewBatteryStill = false
                showsMotion.toggle()
            }
            .help(Text("Preview the motion or the matching still."))

            Button {
                previewBatteryStill.toggle()
                if previewBatteryStill { showsMotion = false }
            } label: {
                Label("On battery", systemImage: previewBatteryStill ? "battery.75percent" : "battery.100percent")
            }
            .tint(previewBatteryStill ? phosphorAmber : nil)
            .help(Text("Preview how this look rests as a still on battery."))

            Button("Apply") { apply() }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent.accent.color)
                .disabled(isWorking || selectedDisplay == nil || controller.store.installedWallpaperID(look.id) == nil)
                .accessibilityIdentifier("after-hours-apply")

            if let undo {
                Button("Undo") { restore(undo) }.disabled(isWorking)
                    .accessibilityIdentifier("after-hours-undo")
            }

            Menu {
                Button("Save display setup…") {
                    layoutName = look.title
                    namesLayout = true
                }
                ForEach(controller.displayLayouts.layouts) { layout in
                    Button(layout.name) {
                        run {
                            try await controller.applyDisplayLayout(layout.id)
                            undo = nil
                            message = String(localized: "Applied \(layout.name).")
                        }
                    }
                }
                Divider()
                let pausesOnBattery = controller.playbackSettings.batteryMode == .pause
                Button {
                    let nextMode: BridgeBatteryMode = pausesOnBattery ? .keepRunning : .pause
                    run {
                        try await controller.setBatteryMode(nextMode)
                        message = nextMode == .pause
                            ? String(localized: "Wallpaper playback will pause on battery.")
                            : String(localized: "Wallpaper playback will keep running on battery.")
                    }
                } label: {
                    if pausesOnBattery {
                        Label("Pause motion on battery", systemImage: "checkmark")
                    } else {
                        Text("Pause motion on battery")
                    }
                }
                Button("Display settings…") { run { try await controller.openSettings(.displays) } }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuIndicator(.hidden)
            .disabled(isWorking)
            .accessibilityLabel(Text("Display setup options"))
        }
    }

    private var availableDisplays: [TargetDisplayChoice] {
        controller.targetDisplayChoices.filter(\.isSelectable)
    }

    private var selectedDisplay: String? {
        if let targetID { return availableDisplays.first(where: { $0.id == targetID })?.id }
        let current = controller.navigation.targetDisplayID
        return availableDisplays.first(where: { $0.id == current })?.id ?? availableDisplays.first?.id
    }

    private var isActiveOnSelectedDisplay: Bool {
        guard let display = selectedDisplay else { return false }
        return controller.store.shownWallpaperID(on: display) == look.id
    }

    private func displaySymbol(for display: TargetDisplayChoice) -> String {
        if display.id == "primary" || display.title.localizedCaseInsensitiveContains("built-in") {
            return "laptopcomputer"
        }
        return "display"
    }

    private func loadThumbnails() {
        var loaded: [AfterHoursLook: NSImage] = [:]
        for item in AfterHoursLook.allCases {
            if let url = item.resource(named: "preview.jpg"), let image = NSImage(contentsOf: url) {
                loaded[item] = image
            }
        }
        thumbnails = loaded
    }

    private func apply() {
        guard let display = selectedDisplay else { return }
        let chosen = look
        run {
            if let receipt = try await controller.store.applyFeaturedWallpaper(chosen, on: display) {
                undo = receipt
                message = String(localized: "Applied \(chosen.title).")
                if !controller.welcomeSeen {
                    controller.markWelcomeSeen()
                    controller.store.supportPrompt?.recordWelcomeGuideEnded()
                }
            } else {
                message = String(localized: "This display already shows \(chosen.title).")
            }
            showsMotion = false
        }
    }

    private func restore(_ receipt: FeaturedWallpaperUndo) {
        run {
            try await controller.store.undoFeaturedWallpaper(receipt)
            undo = nil
            message = String(localized: "Previous wallpaper restored.")
        }
    }

    private func run(_ operation: @escaping @MainActor () async throws -> Void) {
        guard !isWorking else { return }
        isWorking = true
        message = nil
        Task { @MainActor in
            defer { isWorking = false }
            do { try await operation() }
            catch is CancellationError {}
            catch { message = error.localizedDescription }
        }
    }
}

private struct LookDeckCard: View {
    let item: AfterHoursLook
    let image: NSImage?
    let isSelected: Bool
    let isActive: Bool
    let accent: Color
    let surfaceText: Color
    let reduceMotion: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                ZStack(alignment: .topLeading) {
                    Group {
                        if let image {
                            Image(nsImage: image)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Color.black.opacity(0.4)
                        }
                    }
                    .frame(height: 46)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                    Text(verbatim: item.channelCode)
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1.5)
                        .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 3, style: .continuous))
                        .padding(4)
                }
                HStack(spacing: 4) {
                    Text(item.title)
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if isActive {
                        Circle()
                            .fill(accent)
                            .frame(width: 5, height: 5)
                    }
                }
            }
            .padding(5)
            .background(
                isSelected ? accent.opacity(0.14) : surfaceText.opacity(isHovered ? 0.08 : 0.04),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? accent : surfaceText.opacity(isHovered ? 0.18 : 0.08), lineWidth: isSelected ? 1.5 : 1)
            }
            .scaleEffect(!reduceMotion && isHovered ? 1.015 : 1.0)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if reduceMotion {
                isHovered = hovering
            } else {
                withAnimation(.easeOut(duration: 0.14)) { isHovered = hovering }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct DesktopLegibilityOverlay: View {
    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            HStack(spacing: 5) {
                Image(systemName: "apple.logo")
                    .font(.system(size: 7))
                Text(verbatim: "Finder")
                    .font(.system(size: 7, weight: .semibold))
                Spacer()
                Image(systemName: "wifi")
                    .font(.system(size: 6.5))
                Image(systemName: "battery.75percent")
                    .font(.system(size: 7))
            }
            .foregroundStyle(.white.opacity(0.88))
            .padding(.horizontal, 6)
            .frame(height: 13)
            .background(.black.opacity(0.32))

            Spacer()

            VStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    VStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(.white.opacity(0.24))
                            .frame(width: 14, height: 16)
                            .overlay {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .strokeBorder(.white.opacity(0.35), lineWidth: 0.5)
                            }
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(.white.opacity(0.68))
                            .frame(width: index == 1 ? 16 : 12, height: 2.5)
                    }
                }
            }
            .padding(.trailing, 8)
            .padding(.bottom, 12)
        }
    }
}

private struct CRTScanlineOverlay: View {
    var body: some View {
        Canvas { context, size in
            var y: CGFloat = 0
            while y < size.height {
                context.fill(
                    Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                    with: .color(.black.opacity(0.08))
                )
                y += 3
            }
        }
    }
}

private struct AfterHoursMotionPreview: NSViewRepresentable {
    let url: URL
    let isMuted: Bool

    func makeNSView(context: Context) -> PreviewSurface {
        PreviewSurface(url: url, isMuted: isMuted)
    }

    func updateNSView(_ view: PreviewSurface, context: Context) {
        view.player.isMuted = isMuted
    }

    static func dismantleNSView(_ view: PreviewSurface, coordinator: ()) {
        view.player.pause()
    }

    final class PreviewSurface: NSView {
        let player = AVQueuePlayer()
        private var looper: AVPlayerLooper?

        init(url: URL, isMuted: Bool) {
            super.init(frame: .zero)
            wantsLayer = true
            let videoLayer = AVPlayerLayer(player: player)
            videoLayer.videoGravity = .resizeAspectFill
            layer = videoLayer
            player.isMuted = isMuted
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
            player.play()
        }

        required init?(coder: NSCoder) { return nil }
    }
}
