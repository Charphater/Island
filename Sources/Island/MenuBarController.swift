import AppKit
import ServiceManagement

@MainActor
final class MenuBarController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: 214)

    var previewBattery: ((Battery) -> Void)?
    func installShelf(_ state: IslandState) {
        guard let button = item.button else { return }
        button.addSubview(ShelfDropTarget(state: state, frame: button.bounds))
    }

    var slot: NSWindow? { item.button?.window }

    func configure(for screen: NSScreen) {
        let compact = screen.safeAreaInsets.top > 0
        let length: CGFloat = compact ? NSStatusItem.squareLength : 214
        if item.length != length { item.length = length }
        item.button?.image = compact ? NSImage(systemSymbolName: "capsule.fill", accessibilityDescription: "Island") : nil
        item.button?.setAccessibilityLabel("Island")
    }

    override init() {
        super.init()
        item.autosaveName = "IslandCenter"
        if let screen = NSScreen.screens.first { configure(for: screen) }
        let menu = NSMenu()
        let settings = NSMenuItem(title: "Settings", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        submenu.addItem(login)
        submenu.addItem(.separator())
        for (index, title) in ["Preview Charging", "Preview Low Battery"].enumerated() {
            let item = NSMenuItem(title: title, action: #selector(preview(_:)), keyEquivalent: "")
            item.tag = index
            item.target = self
            submenu.addItem(item)
        }
        settings.submenu = submenu
        menu.addItem(settings)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Island", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        item.menu = menu
    }

    @objc private func preview(_ item: NSMenuItem) {
        let charging = item.tag == 0
        previewBattery?(Battery(percent: charging ? 76 : 10, plugged: charging, charging: charging))
    }

    @objc private func toggleLogin(_ sender: NSMenuItem) {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
            sender.state = SMAppService.mainApp.status == .enabled ? .on : .off
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't change Launch at Login"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func quit() { NSApplication.shared.terminate(nil) }
}
