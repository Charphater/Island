import AudioToolbox
import SwiftUI
import CoreAudio
import IOKit.graphics

@MainActor
final class Levels: ObservableObject {
    static let shared = Levels()
    @Published var volume: Float = 0
    @Published var writable = false
    @Published var brightness: Float = 0
    @Published var hardware = false
    private var shade: NSPanel?
    private var device: AudioDeviceID = 0
    private var listener: AudioObjectPropertyListenerBlock?
    private var key = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume, mScope: kAudioDevicePropertyScopeOutput, mElement: 0)
    func connect(_ next: AudioDeviceID) {
        if let listener { AudioObjectRemovePropertyListenerBlock(device, &key, .main, listener) }
        device = next
        let callback: AudioObjectPropertyListenerBlock = { [weak self] _,_ in
            DispatchQueue.main.async { self?.readVolume(announce: true) }
        }
        listener = callback
        AudioObjectAddPropertyListenerBlock(device, &key, .main, callback)
        readVolume(announce: false)
    }
    func readVolume(announce: Bool) {
        var value: Float = 0, size: UInt32 = 4
        var settable = DarwinBoolean(false)
        writable = AudioObjectIsPropertySettable(device, &key, &settable) == 0 && settable.boolValue
        guard AudioObjectGetPropertyData(device, &key, 0, nil, &size, &value) == 0 else { writable = false; return }
        volume = value
        if announce {
            Headphones.shared.banner?(IslandNotice(title: "Volume", detail: "\(Int(value*100))%", symbol: "speaker.wave.2.fill", level: Double(value)))
        }
    }
    func setVolume(_ value: Float) {
        var value = value
        if AudioObjectSetPropertyData(device, &key, 0, nil, 4, &value) == 0 { volume = value }
    }
    private func display(_ value: Float?) -> Bool {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleBacklightDisplay"), &iterator) == KERN_SUCCESS else { return false }
        defer { IOObjectRelease(iterator) }
        let service = IOIteratorNext(iterator)
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }
        var actual: Float = 0
        let key = "brightness" as CFString
        if let value, IODisplaySetFloatParameter(service, 0, key, value) != KERN_SUCCESS { return false }
        guard IODisplayGetFloatParameter(service, 0, key, &actual) == KERN_SUCCESS else { return false }
        brightness = actual
        return true
    }
    func loadDisplay() {
        hardware = display(nil)
        if !hardware { brightness = 1 - Float(shade?.alphaValue ?? 0) }
    }
    func setBrightness(_ value: Float) {
        if hardware { if !display(value) { loadDisplay() }; return }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) else { return }
        if shade == nil {
            let panel = IslandPanel(frame: screen.frame)
            panel.backgroundColor = .black
            panel.level = .mainMenu
            panel.ignoresMouseEvents = true
            shade = panel
        }
        brightness = value
        shade?.setFrame(screen.frame, display: true)
        shade?.alphaValue = CGFloat(1-value)
        if value == 1 { shade?.orderOut(nil) } else { shade?.orderFrontRegardless() }
    }
}
struct LevelStrip: View {
    @ObservedObject var model = Levels.shared
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "speaker.wave.2.fill").frame(width: 24)
                Slider(value: Binding(get: {model.volume}, set: model.setVolume), in: 0...1).disabled(!model.writable)
                Text(model.writable ? "\(Int(model.volume*100))%" : "Fixed").frame(width: 43)
            }
            HStack {
                Image(systemName: "sun.max.fill").frame(width: 24)
                Slider(value: Binding(get: {model.brightness}, set: model.setBrightness), in: 0.25...1)
                Text("\(Int(model.brightness*100))%").frame(width: 43)
            }
            Text(model.hardware ? "Built-in display brightness" : "Software dimming · 100% to reset").font(.caption).foregroundStyle(.secondary)
        }.monospacedDigit().tint(.white).onAppear { model.loadDisplay() }
    }
}
