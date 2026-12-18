import Foundation

@main
struct UtilityTests {
    @MainActor static func main() {
        let suite = "IslandUpdateTests-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        UpdatePreferences.register(in: defaults)
        precondition(UpdatePreferences.automaticInstall(in: defaults))
        precondition(defaults.persistentDomain(forName: suite)?["autoCheck"] == nil)
        defaults.set(false, forKey: "installUpdates")
        UpdatePreferences.register(in: defaults)
        precondition(defaults.bool(forKey: "autoCheck"))
        precondition(!UpdatePreferences.automaticInstall(in: defaults))
        defaults.set(false, forKey: "autoCheck")
        defaults.removeObject(forKey: "installUpdates")
        UpdatePreferences.register(in: defaults)
        precondition(!defaults.bool(forKey: "autoCheck"))
        precondition(!UpdatePreferences.automaticInstall(in: defaults))
        print("PASS: new update defaults, saved opt-outs and disabled automatic checks")
        let lyrics = LyricLine.parse("[offset:100]\n[00:03.10][00:01.10]Line\n[bad]Skip\n[01:62]Invalid")
        precondition(lyrics == [LyricLine(time: 1, text: "Line"), LyricLine(time: 3, text: "Line")])
        precondition(PhoneStatus.battery("83%\n") == 83 && PhoneStatus.battery("105") == nil)
        precondition(PhoneStatus.battery("-1") == nil)
        let headphones = #"{"SPBluetoothDataType":[{"device_connected":[{"AirPods":{"device_batteryLevelLeft":"65%","device_batteryLevelRight":"71%"}}]}]}"#
        precondition(Headphones.levels(Data(headphones.utf8), name: "AirPods") == "L 65%   R 71%")
        precondition(Headphones.levels(Data(headphones.utf8), name: "Other") == nil)
        precondition(ClipboardHistory.excluded(["org.nspasteboard.ConcealedType"]))
        precondition(ClipboardHistory.excluded(["org.nspasteboard.TransientType"]))
        precondition(!ClipboardHistory.excluded(["public.utf8-plain-text"]))
        precondition(Agenda.meetingURL("See https://us02web.zoom.us/j/2345")?.host == "us02web.zoom.us")
        precondition(Agenda.meetingURL("https://evilzoom.us/j/123") == nil)
        precondition(Agenda.meetingURL("https://meet.google.com.example.org/test") == nil)
        precondition(Agenda.meetingURL("http://teams.microsoft.com/test") == nil)
        precondition(Release.version("v1.12.0") == [1,12,0] && Release.version("1.2.0-beta") == nil)
        precondition(Release.version("1.2") == nil)
        let bad = Release(tag_name:"v2.0.0", assets: [.init(name:"Island.dmg",browser_download_url:URL(string:"https://example.org/Island.dmg")!)])
        precondition(bad.download == nil)
        let good = Release(tag_name:"v2.0.0",assets:[.init(name:"Island.dmg",browser_download_url:URL(string:"https://github.com/Charphater/Island/releases/download/v2.0.0/Island.dmg")!)])
        precondition(good.download != nil)
        precondition((try? Installer.signature(URL(fileURLWithPath:"Package.swift"))) == nil)
        print("PASS: timed lyrics, phone file, headphone levels, clipboard exclusions, meeting hosts and release checks")
    }
}
