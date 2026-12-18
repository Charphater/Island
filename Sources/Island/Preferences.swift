import SwiftUI

@MainActor
final class Preferences {
    private var window: NSWindow?
    func show() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: PreferencesView()))
            w.styleMask = [.titled,.closable,.miniaturizable]
            w.title = "Island Settings"
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct PreferencesView: View {
    @AppStorage("islandWidth") private var width = 160.0
    @AppStorage("motionSpeed") private var speed = 1.0
    @AppStorage("tint") private var tint = true
    @AppStorage("autoCheck") private var auto = true
    @AppStorage("installUpdates") private var install = true
    @ObservedObject private var updates = Updates.shared
    var body: some View {
        TabView {
            Form {
                Section("Appearance") {
                    LabeledContent("Width on unnotched displays") {
                        Slider(value: $width, in: 140...240, step: 4).frame(width: 170)
                        Text("\(Int(width)) pt").monospacedDigit()
                    }
                    Toggle("Tint expanded activities", isOn: $tint)
                }
                Section("Motion") {
                    Picker("Animation speed", selection: $speed) {
                        Text("Gentle").tag(0.75)
                        Text("Standard").tag(1.0)
                        Text("Fast").tag(1.25)
                    }.pickerStyle(.segmented)
                    Text("Island respects Reduce Motion in macOS.").foregroundStyle(.secondary)
                }
                Button("Restore appearance") { width = 160; speed = 1; tint = true }
            }.tabItem { Label("Appearance", systemImage: "paintbrush") }
            Form {
                Section("Island " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")) {
                    Toggle("Check GitHub at launch and daily", isOn: $auto)
                        .onChange(of: auto) { enabled in if !enabled { install = false }; Updates.shared.schedule() }
                    Toggle("Install verified updates automatically", isOn: Binding(
                        get: { auto && install }, set: { install = $0 }))
                        .disabled(!auto)
                    Text(updates.status).foregroundStyle(.secondary)
                    HStack {
                        Button("Check Now") { updates.check() }
                        if updates.available?.download != nil {
                            Button("Install and Restart Island") { updates.install() }.buttonStyle(.borderedProminent)
                        }
                        Link("Releases", destination: URL(string:"https://github.com/Charphater/Island/releases")!)
                    }.disabled(updates.busy)
                }
                Text("Island restarts automatically after installation. Installation requires a matching signing certificate. Source builds can be updated by rebuilding.").font(.callout)
            }.tabItem { Label("Updates", systemImage: "arrow.triangle.2.circlepath") }
        }
        .formStyle(.grouped).frame(width: 490, height: 385).padding(16)
        .onChange(of: width) { _ in NotificationCenter.default.post(name: .init("IslandWidthChanged"), object: nil) }
    }
}
