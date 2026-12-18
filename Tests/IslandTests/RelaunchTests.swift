import AppKit

// Run from a disposable agent bundle so the user's Island is never opened or quit.
@main
struct RelaunchTests {
    @MainActor static func main() async throws {
        let app = Bundle.main.bundleURL
        let marker = app.deletingLastPathComponent().appendingPathComponent("started")
        let pid = String(ProcessInfo.processInfo.processIdentifier)
        if !CommandLine.arguments.contains("--test-parent") {
            try pid.write(to: marker, atomically: true, encoding: .utf8)
            let instance = NSApplication.shared
            instance.setActivationPolicy(.accessory)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { NSApp.terminate(nil) }
            instance.run()
            return
        }
        do {
            try await Updates.launchReplacement(at: app.deletingLastPathComponent().appendingPathComponent("Missing.app"))
            fatalError("Missing replacement reported success")
        } catch { }
        try await Updates.launchReplacement(at: app)
        for _ in 0..<100 {
            if let other = try? String(contentsOf: marker, encoding: .utf8), other != pid {
                print("PASS: missing app rejected and replacement launched with a new PID")
                return
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        fatalError("Replacement did not start")
    }
}
