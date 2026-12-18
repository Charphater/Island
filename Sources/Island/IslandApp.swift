import AppKit

@main
struct IslandApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var island: IslandController?
    private var menu: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UpdatePreferences.register()
        let menu = MenuBarController()
        self.menu = menu
        island = IslandController(menu: menu)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
