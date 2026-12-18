import SwiftUI
import CoreAudio

@MainActor
final class Headphones: ObservableObject {
    static let shared = Headphones()
    @Published var output = ""
    @Published var battery = ""
    private let system = AudioObjectID(kAudioObjectSystemObject)
    private var watch: AudioObjectPropertyListenerBlock?
    private var device: AudioDeviceID = 0
    var changed: ((AudioDeviceID) -> Void)?
    var banner: ((IslandNotice) -> Void)?
    private var route = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
    func start() {
        let callback: AudioObjectPropertyListenerBlock = { [weak self] _,_ in
            DispatchQueue.main.async { self?.read() }
        }
        watch = callback
        AudioObjectAddPropertyListenerBlock(system, &route, .main, callback)
        read(initial: true)
    }
    func read(initial: Bool = false) {
        var next: AudioDeviceID = 0
        var size = UInt32(MemoryLayout.size(ofValue: next))
        guard AudioObjectGetPropertyData(system, &route, 0, nil, &size, &next) == noErr, next != device else { return }
        device = next
        changed?(next)
        var key = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        var raw: Unmanaged<CFString>?
        size = UInt32(MemoryLayout.size(ofValue: raw))
        battery = ""
        guard AudioObjectGetPropertyData(next, &key, 0, nil, &size, &raw) == noErr, let raw else { output = ""; return }
        output = raw.takeRetainedValue() as String
        if !initial && output.localizedCaseInsensitiveContains("AirPods") {
            banner?(IslandNotice(title: output, detail: "Connected", symbol: "airpodspro"))
            if UserDefaults.standard.bool(forKey:"accessoryPower") { refresh() }
        }
    }
    static nonisolated func levels(_ data: Data, name: String) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String:Any],
              let groups = json["SPBluetoothDataType"] as? [[String:Any]] else { return nil }
        for group in groups {
            for entry in group["device_connected"] as? [[String:Any]] ?? [] {
                guard let props = entry[name] as? [String:Any] else { continue }
                let keys = [("left","L "),("right","R "),("case","Case "),("main","")]
                let items = keys.compactMap { key, label -> String? in
                    guard let value = props["device_batteryLevel"+key.capitalized] as? String else { return nil }
                    return label + value
                }
                if !items.isEmpty { return items.joined(separator: "   ") }
            }
        }
        return nil
    }
    func refresh() {
        guard battery != "Checking…" else { return }
        let name = output
        battery = "Checking…"
        Task {
            let result = await Task.detached(priority: .utility) { () -> String? in
                let p = Process(), pipe = Pipe()
                p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
                p.arguments = ["SPBluetoothDataType","-json","-timeout","8"]
                p.standardOutput = pipe
                do { try p.run() } catch { return nil }
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                return Self.levels(data, name: name)
            }.value
            guard name == output else { return }
            battery = result ?? "Battery unavailable"
            if let result, UserDefaults.standard.bool(forKey: "accessoryPower") {
                banner?(IslandNotice(title: name, detail: result, symbol: "airpodspro"))
            }
        }
    }
}

struct HeadphoneStrip: View {
    @ObservedObject var model = Headphones.shared
    @AppStorage("accessoryPower") var auto = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(model.output.isEmpty ? "No audio output" : model.output, systemImage: "airpodspro").font(.headline).lineLimit(1)
            Text(model.battery.isEmpty ? "Select AirPods as your audio output." : model.battery).foregroundStyle(.secondary)
            HStack {
                Button("Check battery") { model.refresh() }.buttonStyle(.bordered)
                Toggle("On connect", isOn: $auto).toggleStyle(.switch).controlSize(.small)
            }
        }
    }
}
