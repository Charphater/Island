import SwiftUI

@MainActor
final class FocusControl: ObservableObject {
    static let shared = FocusControl()
    @Published var value = "Focus"
    @Published var running = false
    @Published var enabled = false
    func run() {
        guard !running else { return }
        running = true
        Task {
            defer { running = false }
            let result = await Task.detached(priority: .userInitiated) { () -> String? in
                let process = Process(), pipe = Pipe()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
                process.arguments = ["run","Island Focus"]
                process.standardOutput = pipe
                process.standardInput = FileHandle.nullDevice
                do { try process.run() } catch { return nil }
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                guard process.terminationStatus == 0 else { return nil }
                return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            }.value
            enabled = result == "on"
            switch result {
            case "on": value = "Focus on · last toggle"
            case "off": value = "Focus off · last toggle"
            case nil: value = "Set up Island Focus in Shortcuts"
            default: value = "Shortcut finished · status unknown"
            }
        }
    }
}
struct FocusStrip: View {
    @ObservedObject var model = FocusControl.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(model.value, systemImage: model.enabled ? "moon.fill" : "moon").font(.headline)
            Text("Use a shortcut named Island Focus that toggles Do Not Disturb and returns On or Off.").font(.caption).foregroundStyle(.secondary)
            HStack {
                Button(model.running ? "Running…" : "Run Island Focus") { model.run() }.disabled(model.running)
                Link("Shortcuts",destination: URL(string:"shortcuts://")!)
            }.buttonStyle(.bordered)
        }
    }
}
