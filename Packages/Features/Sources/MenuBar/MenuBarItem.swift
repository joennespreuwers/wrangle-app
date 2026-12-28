import AppKit
import Core
import SwiftUI

/// The icon in the menu bar and its panel.
///
/// AppKit instead of `MenuBarExtra`, because the panel has to open by itself when a card is plugged in, and to stay
/// open while the user picks a folder.
@MainActor
final class MenuBarItem {
    private let model: MenuBarModel
    private let onOpenJob: (Job.ID) -> Void

    private var statusItem: NSStatusItem?
    private lazy var popover = makePopover()
    /// Where the panel points when the icon isn't visible.
    private lazy var anchor = makeAnchor()

    init(model: MenuBarModel, onOpenJob: @escaping (Job.ID) -> Void) {
        self.model = model
        self.onOpenJob = onOpenJob
    }

    func show() {
        guard statusItem == nil else {
            return
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        statusItem = item
        model.onCardInserted = { [weak self] in
            self?.open(isActivating: false)
        }
        model.start()
        followStatus()
    }

    // MARK: - Icon

    private func followStatus() {
        withObservationTracking {
            let icon = MenuBarIcon(status: model.status)
            statusItem?.button?.image = NSImage(systemSymbolName: icon.symbol, accessibilityDescription: icon.label)
            statusItem?.button?.toolTip = icon.label
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.followStatus()
            }
        }
    }

    // MARK: - Panel

    private func makePopover() -> NSPopover {
        let popover = NSPopover()
        // Stays open next to the Finder and the folder panel. The icon or Close closes it.
        popover.behavior = .applicationDefined
        let controller = NSHostingController(
            rootView: MenuBarPanel(
                model: model,
                onOpenApp: { [weak self] id in
                    self?.openApp(showing: id)
                },
                onClose: { [weak self] in
                    self?.popover.close()
                }
            )
        )
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        return popover
    }

    @objc
    private func toggle() {
        if popover.isShown {
            popover.close()
        } else {
            model.recheck()
            open(isActivating: true)
        }
    }

    /// - Parameter isActivating: Only when the user asked for the panel. A card that's plugged in shouldn't take the
    ///   keyboard from what they're typing.
    private func open(isActivating: Bool) {
        guard let button = statusItem?.button, !popover.isShown, let view = visibleView(for: button) else {
            return
        }

        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        if isActivating {
            NSApp.activate()
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    /// The icon can be off the screen: behind the notch when the menu bar is full, or put away by an app that tidies the
    /// menu bar. The panel then opens at the top right.
    private func visibleView(for button: NSStatusBarButton) -> NSView? {
        if let frame = button.window?.frame, NSScreen.screens.contains(where: { $0.frame.contains(frame) }) {
            return button
        }
        guard let screen = NSScreen.main else {
            return nil
        }

        anchor.setFrameOrigin(NSPoint(x: screen.visibleFrame.maxX - 220, y: screen.visibleFrame.maxY))
        anchor.orderFrontRegardless()
        return anchor.contentView
    }

    private func makeAnchor() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: 1,
                height: 1
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        return panel
    }

    private func openApp(showing id: Job.ID?) {
        popover.close()
        if let id {
            onOpenJob(id)
        }
        // Like a click in the Dock: brings the window to the front, or makes a new one when it was closed.
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: NSWorkspace.OpenConfiguration())
    }
}
