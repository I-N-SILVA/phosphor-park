import AppKit
import AVFoundation
import SwiftUI

/// The starter collection sits alongside the full library. Motion runs only on request.
struct AfterHoursShelf: View {
    @Environment(PanelController.self) private var controller
    @State private var look: AfterHoursLook = .rainTerminal
    @State private var expanded = true
    @State private var showsMotion = false
    @State private var isWorking = false
    @State private var undo: FeaturedWallpaperUndo?
    @State private var message: String?
    @State private var targetID: String?

    private let mint = Color(red: 0.49, green: 0.90, blue: 0.74)
    private let cream = Color(red: 0.95, green: 0.92, blue: 0.85)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                expanded.toggle()
                if !expanded { showsMotion = false }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                    Text("After Hours").font(.headline)
                    Spacer()
                    Text("Phosphor Park").font(.system(.caption, design: .monospaced))
                        .foregroundStyle(mint)
                }
                .padding(.horizontal, 12)
                .frame(height: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(expanded ? Text("Expanded") : Text("Collapsed"))
            if expanded {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        framedArtwork(width: 200, height: 112)
                        controls.frame(minWidth: 210)
                    }
                    HStack(spacing: 8) {
                        framedArtwork(width: 112, height: 88)
                        controls.frame(minWidth: 190)
                    }
                    controls
                }
                .padding([.horizontal, .bottom], 12)
            }
            if let message {
                Text(message).font(.caption)
                    .padding([.horizontal, .bottom], 10)
                    .accessibilityIdentifier("after-hours-status")
            }
        }
        .padding(3)
        .foregroundStyle(cream)
        .background(Color(red: 0.07, green: 0.10, blue: 0.13), in: RoundedRectangle(cornerRadius: 12))
        .environment(\.colorScheme, .dark)
        .padding(.horizontal, 12)
        .padding(.bottom, 7)
        .onChange(of: look) { showsMotion = false; message = nil }
        .onChange(of: controller.presentation.isVisible) {
            if !controller.presentation.isVisible { showsMotion = false }
        }
    }

    private func framedArtwork(width: CGFloat, height: CGFloat) -> some View {
        artwork.frame(width: width, height: height).clipped()
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 7) {
            Picker("Wallpaper", selection: $look) {
                ForEach(AfterHoursLook.allCases) { item in Text(item.title).tag(item) }
            }
            Picker("Display", selection: Binding(
                get: { selectedDisplay ?? "" }, set: { targetID = $0 }
            )) {
                ForEach(availableDisplays) { display in Text(display.title).tag(display.id) }
            }
            .disabled(availableDisplays.isEmpty)
            actions
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .controlSize(.small)
    }

    @ViewBuilder private var artwork: some View {
        if showsMotion, let video = look.resource(named: "loop.mp4") {
            AfterHoursMotionPreview(url: video).id(look)
                .accessibilityHidden(true)
        } else if let still = look.resource(named: "preview.jpg"), let image = NSImage(contentsOf: still) {
            Image(nsImage: image).resizable().scaledToFill().accessibilityHidden(true)
        }
    }

    private var actions: some View {
        HStack(spacing: 7) {
            Button(showsMotion ? "See still" : "Play preview") { showsMotion.toggle() }
                .help(Text("Preview the motion or the matching still."))
            Button("Apply") { apply() }
                .buttonStyle(.borderedProminent)
                .tint(mint)
                .foregroundStyle(.black)
                .disabled(isWorking || selectedDisplay == nil || controller.store.installedWallpaperID(look.id) == nil)
                .accessibilityIdentifier("after-hours-apply")
            if let undo {
                Button("Undo") { restore(undo) }.disabled(isWorking)
                    .accessibilityIdentifier("after-hours-undo")
            }
        }
    }

    private var availableDisplays: [TargetDisplayChoice] {
        controller.targetDisplayChoices.filter(\.isSelectable)
    }

    private var selectedDisplay: String? {
        if let targetID, availableDisplays.contains(where: { $0.id == targetID }) { return targetID }
        let current = controller.navigation.targetDisplayID
        return availableDisplays.first(where: { $0.id == current })?.id ?? availableDisplays.first?.id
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
            catch { message = error.localizedDescription }
        }
    }
}

private struct AfterHoursMotionPreview: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> PreviewSurface {
        PreviewSurface(url: url)
    }

    func updateNSView(_ view: PreviewSurface, context: Context) {}

    static func dismantleNSView(_ view: PreviewSurface, coordinator: ()) {
        view.player.pause()
    }

    final class PreviewSurface: NSView {
        let player = AVQueuePlayer()
        private var looper: AVPlayerLooper?

        init(url: URL) {
            super.init(frame: .zero)
            wantsLayer = true
            let videoLayer = AVPlayerLayer(player: player)
            videoLayer.videoGravity = .resizeAspectFill
            layer = videoLayer
            player.isMuted = true
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
            player.play()
        }

        required init?(coder: NSCoder) { return nil }
    }
}
