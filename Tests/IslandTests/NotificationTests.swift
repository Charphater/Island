import AppKit

@main
struct NotificationTests {
    @MainActor static func main() {
        let fields = ["title": "Messages", "body": "Hello", "subtitle": "From Sam"]
        let visible = BannerReader.notice(fields, privateMode: false)
        precondition(visible == IslandNotice(title: "Messages", detail: "Hello"))
        precondition(BannerReader.notice(fields, privateMode: true) == IslandNotice(title: "New notification", detail: ""))
        let state = IslandState(layout: ScreenLayout(frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            topInset: 0, leftArea: nil, rightArea: nil))
        let call = IncomingCall.match(labels: [], fields: ["title": "Sam", "body": "Incoming FaceTime call"],
                                      dedicated: false, hidden: false)!
        precondition(call.title == "Sam" && call.isCall)
        let hu = IncomingCall.match(labels: [], fields: ["title": "Anna", "body": "Bejövő FaceTime‑hívás"],
                                    dedicated: false, hidden: false)
        precondition(hu?.title == "Anna" && hu?.isCall == true)
        let hidden = IncomingCall.match(labels: ["Fogadás", "Elutasítás"], fields: ["title": "Secret"],
                                        dedicated: true, hidden: true)
        precondition(hidden?.title == "Incoming call")
        precondition(IncomingCall.match(labels: ["Accept", "Decline"], fields: [:], dedicated: true, hidden: true) != nil)
        precondition(IncomingCall.match(labels: ["Accept", "Decline"], fields: [:], dedicated: false, hidden: true) == nil)
        for text in ["Missed call", "Nem fogadott hívás", "Can you call me?", "FaceTime", "Call ended"] {
            precondition(IncomingCall.match(labels: [], fields: ["body":text], dedicated: false, hidden: false) == nil)
        }
        state.notify(visible)
        precondition(state.notice == visible)
        state.notify(call)
        state.notify(visible)
        state.show(Battery(percent: 90, plugged: true, charging: true))
        precondition(state.notice == call && state.battery == nil)
        state.dismissNotice()
        precondition(state.notice == nil)
        state.notify(call, preview: true)
        state.shelf.targeted = true
        state.hover(true)
        precondition(state.notice == nil)
        state.notify(call)
        precondition(state.notice == nil)
        state.shelf.targeted = false
        print("PASS: incoming call matching, privacy, priority, dismissal and file drag")
        let other = IslandState(layout: state.layout)
        other.notify(.preview)
        precondition(other.notice == .preview)
        other.shelf.targeted = true
        other.hover(true)
        precondition(other.notice == nil)
        other.notify(visible)
        precondition(other.notice == nil)
        other.shelf.targeted = false
        other.notify(visible)
        precondition(other.notice == nil)
        other.show(Battery(percent: 8, plugged: false, charging: false))
        other.notify(visible)
        precondition(other.battery?.percent == 8 && other.notice == nil)
        other.notify(.preview, preview: true)
        precondition(other.notice == .preview && other.battery == nil)
        RunLoop.main.run(until: Date().addingTimeInterval(4.3))
        precondition(other.notice == nil)
        print("Notification presentation, privacy, interruption and timeout checks passed")
        if AXIsProcessTrusted(), let process = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first {
            let monitor = NotificationMonitor()
            print("Notification Center observer connected:", monitor.connected)
            print("Visible banners during test:", BannerReader.scan(pid: process.processIdentifier, privateMode: true).count)
        }
    }
}
