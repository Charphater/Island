import AppKit
import SwiftUI

final class IslandHost: NSHostingView<IslandView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class IslandController {
    private struct Display {
        let panel: IslandPanel
        let state: IslandState
    }
    private var displays: [CGDirectDisplayID: Display] = [:]
    private let shelf = FileShelf()
    private let countdown = Countdown()
    private let privacy = PrivacyActivity()
    private let media = NowPlaying()
    private let menu: MenuBarController
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var screenObserver: NSObjectProtocol?
    private var spaceObserver: NSObjectProtocol?
    private var power: BatteryMonitor?

    init(menu: MenuBarController) {
        self.menu = menu
        Updates.shared.waitForCountdown = { [weak countdown] in
            guard let countdown else { return }
            for await phase in countdown.$phase.values {
                if phase == .idle || phase == .finished { return }
            }
        }
        Headphones.shared.banner = { [weak self] in self?.active?.notify($0) }
        Headphones.shared.changed = { Levels.shared.connect($0) }
        Headphones.shared.start()
        refresh()
        menu.notifications.callEnded = { [weak self] in
            for display in self?.displays.values ?? [:].values where display.state.notice?.isCall == true {
                display.state.dismissNotice()
            }
        }
        menu.notifications.receive = { [weak self] in self?.active?.notify($0) }
        menu.previewBattery = { [weak self] in self?.active?.show($0) }
        power = BatteryMonitor { [weak self] in self?.active?.show($0) }
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in self?.updatePointer() }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            self?.updatePointer()
            return event
        }
        observers.append(NotificationCenter.default.addObserver(forName: .init("IslandWidthChanged"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        })
        observers.append(NotificationCenter.default.addObserver(forName: .init("IslandUpdateReady"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.active?.notify(IslandNotice(title: Updates.shared.status, detail: "Island Settings → Updates")) }
        })
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
    }

    private var active: IslandState? {
        let mouse = NSEvent.mouseLocation
        return displays.values.first { $0.state.layout.screenFrame.contains(mouse) }?.state ?? menu.island
    }

    private func makeDisplay(_ layout: ScreenLayout) -> Display {
        let state = IslandState(layout: layout, shelf: shelf)
        let panel = IslandPanel(frame: layout.panelFrame)
        let host = IslandHost(rootView: IslandView(state: state, countdown: countdown, privacy: privacy, media: media))
        host.safeAreaRegions = []
        host.sizingOptions = []
        let container = ShelfDropTarget(state: state, frame: NSRect(origin: .zero, size: layout.panelSize))
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        panel.contentView = container
        state.onFrame = { [weak self] in self?.updatePointer() }
        panel.onTopClick = { [weak menu] in menu?.openMenu() }
        return Display(panel: panel, state: state)
    }

    private func refresh() {
        var next: [CGDirectDisplayID: Display] = [:]
        for screen in NSScreen.screens {
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { continue }
            var layout = ScreenLayout(screen: screen)
            let display = displays[id.uint32Value] ?? makeDisplay(layout)
            layout.showsActivity = layout.hasNotch && display.state.layout.showsActivity
            if display.state.layout != layout { display.state.layout = layout }
            display.panel.topHeight = layout.hasNotch ? layout.notchHeight + 5 : layout.barHeight
            display.panel.setFrame(layout.panelFrame, display: true)
            display.panel.orderFrontRegardless()
            if next.isEmpty { menu.island = display.state }
            next[id.uint32Value] = display
        }
        for (id, display) in displays where next[id] == nil {
            display.state.onFrame = nil
            display.panel.close()
        }
        displays = next
        updatePointer()
    }

    private func updatePointer() {
        let point = NSEvent.mouseLocation
        for display in displays.values {
            let state = display.state
            let inside = state.layout.contains(globalPoint: point, progress: state.progress)
            if display.panel.ignoresMouseEvents == inside { display.panel.ignoresMouseEvents = !inside }
            state.hover(inside)
        }
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
    }
}
