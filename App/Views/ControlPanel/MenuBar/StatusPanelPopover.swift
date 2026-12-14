import AppKit
import Combine
import QuartzCore
import SwiftUI

/// The popover the menu bar icon opens: `StatusPanelView` under the icon, transient, so a click
/// anywhere else closes it.
///
/// Each opening builds the controller and the hosting view afresh and starts the controller; the
/// close stops it and lets both go, so nothing the panel needs runs while it is closed. What
/// outlives an opening is two small facts: the display it showed and its quick-switcher batch,
/// which the next batch avoids. Opening it does not activate the app; an action that opens a
/// window closes it first (`StatusPanelController.openControlPanel`).
@MainActor
final class StatusPanelPopover: NSObject, NSPopoverDelegate {
  private weak var source: (any StatusPanelSource)?
  private let reduceMotion: @MainActor () -> Bool
  private let makePopover: @MainActor () -> NSPopover
  private var popover: NSPopover?
  private var anchorWindow: NSPanel?
  private var displayOptionsChanges: AnyCancellable?
  private(set) var controller: StatusPanelController?
  private var lastDisplayID: String?
  private var lastStrip: [String] = []
  /// When the popover last began to close, by the system's uptime clock.
  private var closedAt: TimeInterval?
  /// How soon after a close a click on the icon is the one that closed it rather than a new one.
  private static let closingClick: TimeInterval = 0.3
  private static let entranceKey = "statusPanelEntrance"
  /// Space reserved for the popover arrow and breathing room below the menu bar and above the Dock.
  nonisolated static let verticalMargin: CGFloat = 48
  /// Floor so the popover remains usable even on an unexpectedly small visible frame.
  nonisolated static let minimumMaxHeight: CGFloat = 320
  /// Fallback maximum height when no screen visible frame is available.
  nonisolated static let defaultMaxHeight: CGFloat = 720

  init(
    source: any StatusPanelSource,
    reduceMotion: @escaping @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
    makePopover: @escaping @MainActor () -> NSPopover = { NSPopover() }
  ) {
    self.source = source
    self.reduceMotion = reduceMotion
    self.makePopover = makePopover
  }

  /// Maximum content height for a popover anchored on a screen with `visibleFrame`.
  ///
  /// `NSHostingController.sizingOptions = [.preferredContentSize]` sizes the popover to its
  /// content; passing this cap lets `StatusPanelView` size naturally when it fits and scroll its
  /// body above the pinned footer on shorter screens without ever collapsing.
  nonisolated static func maxContentHeight(for visibleFrame: NSRect?) -> CGFloat {
    guard let visibleFrame, visibleFrame.height > 0 else { return defaultMaxHeight }
    return max(minimumMaxHeight, (visibleFrame.height - verticalMargin).rounded(.down))
  }

  nonisolated static func fixedAnchor(
    button: NSRect, click: NSPoint, screen: NSRect, barHeight: CGFloat, autoHides: Bool
  ) -> NSRect? {
    let hit = button.contains(click)
    guard autoHides || !hit else { return nil }
    let x = min(max(hit ? button.midX : click.x, screen.minX + 1), screen.maxX - 1)
    return NSRect(x: x - 1, y: screen.maxY - barHeight - 1, width: 2, height: 1)
  }

  private func positioningView(for button: NSView) -> NSView {
    guard let window = button.window, NSApp.currentEvent?.type == .leftMouseUp else { return button }
    let click = NSEvent.mouseLocation
    guard let screen = NSScreen.screens.first(where: { NSMouseInRect(click, $0.frame, false) }) else { return button }
    let inset = screen.frame.maxY - screen.visibleFrame.maxY
    guard let frame = Self.fixedAnchor(
      button: window.convertToScreen(button.convert(button.bounds, to: nil)), click: click, screen: screen.frame,
      barHeight: max(inset, screen.safeAreaInsets.top, NSStatusBar.system.thickness),
      autoHides: inset <= 1 || NSApp.currentSystemPresentationOptions.contains(.autoHideMenuBar)
    ) else { return button }

    let anchor = NSPanel(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    guard let view = anchor.contentView else { return button }
    anchor.backgroundColor = .clear
    anchor.isOpaque = false
    anchor.hasShadow = false
    anchor.ignoresMouseEvents = true
    anchor.hidesOnDeactivate = false
    anchor.isExcludedFromWindowsMenu = true
    anchor.isRestorable = false
    anchor.setAccessibilityElement(false)
    anchor.level = .statusBar
    anchor.collectionBehavior = [.transient, .ignoresCycle, .fullScreenAuxiliary]
    anchor.animationBehavior = .none
    anchor.orderFrontRegardless()
    anchorWindow = anchor
    return view
  }

  var isShown: Bool { popover?.isShown ?? false }

  /// Opens the panel under `button`, or closes it when it is open. Returns whether it opened.
  @discardableResult
  func toggle(from button: NSView) -> Bool {
    if let popover, popover.isShown {
      popover.performClose(nil)
      return false
    }
    // A transient popover closes on the press outside it, so the release of a click on the icon
    // that closed it must not open it again.
    if let closedAt, ProcessInfo.processInfo.systemUptime - closedAt < Self.closingClick { return false }
    return show(from: button)
  }

  func close() {
    popover?.performClose(nil)
  }

  private func show(from button: NSView) -> Bool {
    guard let source, popover == nil else { return false }
    let anchor = positioningView(for: button)
    let screen = anchor.window?.screen ?? NSScreen.main ?? NSScreen.screens.first
    let controller = StatusPanelController(
      source: source, display: lastDisplayID, previousStrip: lastStrip,
      coverDisplayScale: screen?.backingScaleFactor ?? 2,
      dismiss: { [weak self] in self?.close() })
    var available = screen?.visibleFrame
    if let anchorWindow, let visible = available {
      available?.size.height = min(visible.maxY, anchorWindow.frame.minY) - visible.minY
    }
    let maxHeight = Self.maxContentHeight(for: available)
    let hosting = NSHostingController(
      rootView: StatusPanelRoot(controller: controller, maxHeight: maxHeight))
    hosting.sizingOptions = [.preferredContentSize]
    let popover = makePopover()
    popover.behavior = .transient
    popover.animates = !reduceMotion()
    popover.delegate = self
    popover.contentViewController = hosting
    self.controller = controller
    self.popover = popover
    controller.start()
    popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
    if anchorWindow != nil && !popover.isShown {
      tearDown()
      return false
    }
    return true
  }

  func popoverWillShow(_ notification: Notification) {
    displayOptionsChanges = NSWorkspace.shared.notificationCenter
      .publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.displayOptionsChanged() }
    guard let popover, popover.animates, let view = popover.contentViewController?.view else { return }
    view.wantsLayer = true
    guard let layer = view.layer else { return }
    let spring = CASpringAnimation(perceptualDuration: 0.28, bounce: 0.12)
    spring.keyPath = "transform.translation.y"
    spring.fromValue = (layer.superlayer?.isGeometryFlipped ?? view.isFlipped) ? -8 : 8
    spring.toValue = 0
    spring.isAdditive = true
    spring.duration = spring.settlingDuration
    layer.add(spring, forKey: Self.entranceKey)
  }

  private func displayOptionsChanged() {
    guard let popover else { return }
    popover.animates = !reduceMotion()
    if !popover.animates {
      popover.contentViewController?.view.layer?.removeAnimation(forKey: Self.entranceKey)
    }
  }

  func popoverWillClose(_ notification: Notification) {
    closedAt = ProcessInfo.processInfo.systemUptime
    popover?.contentViewController?.view.layer?.removeAnimation(forKey: Self.entranceKey)
  }

  func popoverDidClose(_ notification: Notification) {
    tearDown()
  }

  private func tearDown() {
    displayOptionsChanges = nil
    if let controller {
      lastDisplayID = controller.displayID
      lastStrip = controller.stripIDs
      controller.stop()
    }
    controller = nil
    popover?.contentViewController = nil
    popover?.delegate = nil
    popover = nil
    anchorWindow?.orderOut(nil)
    anchorWindow = nil
  }
}
