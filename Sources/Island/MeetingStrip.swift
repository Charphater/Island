import SwiftUI

@MainActor
final class Meeting: ObservableObject {
    static let shared = Meeting()
    @Published var since: Date?
    @Published var note = "Start the timer when you join."
    enum Client: String, CaseIterable {
        case zoom = "Zoom", teams = "Teams", meet = "Meet"
        var ids: [String] {
            switch self {
            case .zoom: return ["us.zoom.xos"]
            case .teams: return ["com.microsoft.teams2", "com.microsoft.teams"]
            case .meet: return ["com.apple.Safari","com.google.Chrome","org.mozilla.firefox","com.microsoft.edgemac","company.thebrowser.Browser"]
            }
        }
        func shortcut(camera: Bool) -> (CGKeyCode, CGEventFlags) {
            switch self {
            case .zoom: return (camera ? 9 : 0, [.maskCommand,.maskShift])
            case .teams: return (camera ? 14 : 46, [.maskCommand,.maskShift])
            case .meet: return (camera ? 14 : 2, [.maskCommand])
            }
        }
    }
    @Published var client: Client = .zoom
    func toggle(camera: Bool) {
        guard let app = NSWorkspace.shared.frontmostApplication, client.ids.contains(app.bundleIdentifier ?? "") else {
            note = client == .meet ? "Bring your Meet tab to the front." : "Bring \(client.rawValue) to the front."
            return
        }
        guard AXIsProcessTrusted() else {
            _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary)
            note = "Allow Accessibility, then try again."
            return
        }
        if client == .meet {
            var window: CFTypeRef?, title: CFTypeRef?
            let target = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(target, 0.25)
            guard AXUIElementCopyAttributeValue(target,kAXFocusedWindowAttribute as CFString,&window) == .success,
                  let window, CFGetTypeID(window) == AXUIElementGetTypeID(),
                  AXUIElementCopyAttributeValue(window as! AXUIElement,kAXTitleAttribute as CFString,&title) == .success,
                  (title as? String)?.localizedCaseInsensitiveContains("Meet") == true else { note = "Select the active Meet tab first."; return }
        }
        let (key, flags) = client.shortcut(camera: camera)
        for down in [true,false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down) else { return }
            event.flags = flags
            event.postToPid(app.processIdentifier)
        }
        note = "Shortcut sent. Check \(client.rawValue) for status."
    }
}
struct MeetingStrip: View {
    @ObservedObject var model = Meeting.shared
    var body: some View {
        VStack(spacing: 5) {
            Picker("", selection: $model.client) {
                ForEach(Meeting.Client.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).labelsHidden()
            HStack {
                Button { model.toggle(camera: false) } label: { Image(systemName: "mic.fill") }.help("Toggle microphone")
                Button { model.toggle(camera: true) } label: { Image(systemName: "video.fill") }.help("Toggle camera")
                Spacer()
                if let since = model.since { Text(since, style: .timer).monospacedDigit().frame(width: 65) }
                Button(model.since == nil ? "Start timer" : "Stop") { model.since = model.since == nil ? Date() : nil }
            }.buttonStyle(.bordered)
            Text(model.note).lineLimit(1).font(.caption).foregroundStyle(.secondary)
        }
    }
}
