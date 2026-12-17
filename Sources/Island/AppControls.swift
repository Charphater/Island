import AppKit
import SwiftUI

enum Shortcut: String, CaseIterable {
    case back = "Back", forward = "Forward", reload = "Reload", tab = "Next tab"
    case find = "Find", copy = "Copy", paste = "Paste", undo = "Undo", all = "Select all"
    var spec: (String, CGKeyCode) {
        switch self {
        case .back: return ("chevron.left", 33)
        case .forward: return ("chevron.right", 30)
        case .reload: return ("arrow.clockwise", 15)
        case .tab: return ("rectangle.on.rectangle", 48)
        case .find: return ("magnifyingglass", 3)
        case .copy: return ("doc.on.doc", 8)
        case .paste: return ("doc.on.clipboard", 9)
        case .undo: return ("arrow.uturn.backward", 6)
        case .all: return ("square.dashed", 0)
        }
    }
}

@MainActor
final class AppControls: NSObject, ObservableObject {
    @Published var current: NSRunningApplication?
    @Published var recent: [NSRunningApplication] = []
    @Published var windowTitle = ""
    var expanded = false
    private var request = 0

    func readTitle(_ visible: Bool) {
        expanded = visible
        request += 1
        let token = request
        windowTitle = ""
        guard visible, let pid = current?.processIdentifier, AXIsProcessTrusted() else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.25)
            var window: CFTypeRef?
            var title: CFTypeRef?
            guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &window) == .success,
                  let window, CFGetTypeID(window) == AXUIElementGetTypeID() else { return }
            let element = window as! AXUIElement
            AXUIElementSetMessagingTimeout(element, 0.25)
            guard AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &title) == .success,
                  let text = title as? String else { return }
            DispatchQueue.main.async {
                if self.request == token { self.windowTitle = text }
            }
        }
    }

    @Published var message = ""
    var browser: Bool {
        guard let id = current?.bundleIdentifier?.lowercased() else { return false }
        return ["safari", "chrome", "chromium", "firefox", "mullvadbrowser", "brave.browser",
                "edgemac", "opera", "vivaldi", "thebrowser.browser", "zen.browser"].contains { id.contains($0) }
    }
    override init() {
        super.init()
        let ws = NSWorkspace.shared
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didLaunchApplicationNotification] {
            ws.notificationCenter.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        refresh()
    }
    @objc func refresh() {
        let ws = NSWorkspace.shared
        let front = ws.frontmostApplication
        let candidates = [current].compactMap { $0 } + recent + ws.runningApplications
        var seen = Set<pid_t>()
        recent = candidates.filter {
            $0.activationPolicy == .regular && !$0.isTerminated && $0 != front &&
            seen.insert($0.processIdentifier).inserted
        }
        current = front
        readTitle(expanded)
        message = ""
    }
    func send(_ shortcut: Shortcut) {
        guard let app = current, app.isActive, !app.isTerminated else { refresh(); return }
        guard AXIsProcessTrusted() else {
            message = "Allow Island in Privacy & Security → Accessibility"
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
            return
        }
        message = ""
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: shortcut.spec.1, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: shortcut.spec.1, keyDown: false),
              app.isActive else { return }
        for event in [down, up] {
            event.flags = shortcut == .tab ? .maskControl : .maskCommand
            event.postToPid(app.processIdentifier)
        }
        if browser {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.readTitle(self.expanded) }
        }
    }
}

struct ActionChip: View {
    let title: String
    let icon: String
    var accent = false
    var tint = Color.white
    let action: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                .frame(width: 32, height: 32)
                .foregroundStyle(accent ? Color.black : Color.white)
                .background(accent ? tint : Color.white.opacity(over ? 0.19 : 0.001), in: Circle())
                .contentShape(Rectangle())
                .scaleEffect(over ? 1.08 : 1)
                .animation(.easeOut(duration: 0.14), value: over)
        }.buttonStyle(.plain).onHover { over = $0 }.help(title).accessibilityLabel(title)
    }
}

struct AppStrip: View {
    @ObservedObject var apps: AppControls
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 7) {
                if let image = apps.current?.icon { Image(nsImage: image).resizable().frame(width: 44,height: 44) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(apps.current?.localizedName ?? "Island").font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    if !apps.windowTitle.isEmpty {
                        Text(apps.windowTitle).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1).help(apps.windowTitle)
                    }
                }
                Spacer()
                ForEach(apps.recent.prefix(4), id: \.processIdentifier) { app in
                    if let image = app.icon {
                        Button { _ = app.activate(options: []) } label: {
                            Image(nsImage: image).resizable().frame(width: 32, height: 32)
                        }.buttonStyle(.plain).help(app.localizedName ?? "Switch app")
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(apps.browser ? [.back, .forward, .reload, .tab, .find, .copy, .paste] as [Shortcut] :
                            [.undo, .all, .copy, .paste, .find], id: \.self) { key in
                    ActionChip(title: key.rawValue, icon: key.spec.0) { apps.send(key) }.frame(maxWidth: .infinity)
                }
                Divider().frame(height: 17).padding(.horizontal, 4)
                ActionChip(title: "Hide app", icon: "eye.slash") { _ = apps.current?.hide() }
            }
            .padding(.horizontal, 6).padding(.vertical, 3)

        }
        .overlay(alignment: .bottom) {
            if !apps.message.isEmpty {
                Button { apps.message = "" } label: {
                    Text(apps.message).font(.system(size: 12)).frame(maxWidth: .infinity, minHeight: 38)
                        .background(Color(white: 0.14), in: Capsule())
                }.buttonStyle(.plain)
            }
        }
    }
}
