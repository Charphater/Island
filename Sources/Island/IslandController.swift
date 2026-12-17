import AppKit
import SwiftUI

final class IslandHost: NSHostingView<IslandView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class IslandController {
    private let panel: IslandPanel
    private let state: IslandState
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var spaceObserver: NSObjectProtocol?

    private var power: BatteryMonitor?
    private let menu: MenuBarController
    private var pendingMove: DispatchWorkItem?
    private var slotObserver: NSObjectProtocol?

    init?(menu: MenuBarController) {
        self.menu = menu
        guard let screen = NSScreen.screens.first else { return nil }
        let layout = ScreenLayout(screen: screen, slot: menu.slot?.frame)
        state = IslandState(layout: layout)
        panel = IslandPanel(frame: layout.panelFrame)
        let host = IslandHost(rootView: IslandView(state: state))
        host.safeAreaRegions = []
        let container = ShelfDropTarget(state: state, frame: NSRect(origin: .zero, size: layout.panelSize))
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        panel.contentView = container
        menu.installShelf(state)
        menu.island = state
        menu.notifications.callEnded = { [weak state] in
            if state?.notice?.isCall == true { state?.dismissNotice() }
        }
        menu.notifications.receive = { [weak state] in state?.notify($0) }
        // AppKit finalizes the status item's position after launch.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.positionPanel()
        }
        state.onFrame = { [weak self] in self?.updatePointer() }
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in self?.updatePointer() }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            self?.updatePointer()
            return event
        }
        if let slot = menu.slot {
            slotObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didMoveNotification, object: slot, queue: .main
            ) { [weak self] _ in MainActor.assumeIsolated { self?.scheduleMove() } }
        }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.updateScreen() } }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.positionPanel() } }
        panel.orderFrontRegardless()
        updatePointer()
        menu.previewBattery = { [weak state] in state?.show($0) }
        power = BatteryMonitor { [weak state] in state?.show($0) }
    }

    private func updatePointer() {
        let point = NSEvent.mouseLocation
        let inside = state.layout.contains(globalPoint: point, progress: state.progress)
        // NSView.hitTest alone cannot forward a click to a different application.
        // Switch the whole panel's event acceptance using its actual visible path.
        // Let the native status button handle Settings, Quit and Command-drag.
        let ignore = !inside || state.layout.inStatusRow(point)
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
        state.hover(inside)
    }

    private func updateScreen() {
        guard let screen = NSScreen.screens.first else { panel.orderOut(nil); return }
        menu.configure(for: screen)
        positionPanel()
    }

    private func scheduleMove() {
        pendingMove?.cancel()
        let move = DispatchWorkItem { [weak self] in self?.positionPanel() }
        pendingMove = move
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: move)
    }

    private func positionPanel() {
        guard let screen = NSScreen.screens.first else { return }
        let next = ScreenLayout(screen: screen, slot: menu.slot?.frame)
        if state.layout != next { state.layout = next }
        if panel.frame != next.panelFrame { panel.setFrame(next.panelFrame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        updatePointer()
    }

    deinit {
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        if let slotObserver { NotificationCenter.default.removeObserver(slotObserver) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
    }
}
