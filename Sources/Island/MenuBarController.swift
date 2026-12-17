import AppKit
import ServiceManagement

@MainActor
final class MenuBarController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: 214)

    let notifications = NotificationMonitor()
    weak var island: IslandState?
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
        for (index, label) in ["Mirror Notifications", "Hide Notification Text", "Preview Notification", "Preview Incoming Call"].enumerated() {
            let option = NSMenuItem(title: label, action: #selector(notificationOption(_:)), keyEquivalent: "")
            option.target = self
            option.tag = index
            if index == 0 { option.state = notifications.connected ? .on : .off }
            if index == 1 { option.state = UserDefaults.standard.bool(forKey: "HideBannerText") ? .on : .off }
            submenu.addItem(option)
        }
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

    @objc private func notificationOption(_ sender: NSMenuItem) {
        let defaults = UserDefaults.standard
        switch sender.tag {
        case 0:
            let enable = sender.state != .on
            if enable && !AXIsProcessTrusted() {
                _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
                return
            }
            defaults.set(!enable, forKey: "DisableBanners")
            notifications.connect()
            sender.state = notifications.connected ? .on : .off
            island?.dismissNotice()
        case 1:
            let hide = sender.state != .on
            defaults.set(hide, forKey: "HideBannerText")
            sender.state = hide ? .on : .off
            island?.dismissNotice()
            notifications.connect()
        case 3:
            island?.notify(IslandNotice(title: "Incoming call", detail: "Preview • FaceTime", isCall: true), preview: true)
        default:
            let hidden = defaults.bool(forKey: "HideBannerText")
            island?.notify(hidden ? IslandNotice(title: "New notification", detail: "") : .preview, preview: true)
        }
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
