import SwiftUI
import IOKit
import UniformTypeIdentifiers

enum PhoneStatus {
    static func usbConnected() -> Bool {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostDevice"), &iterator) == KERN_SUCCESS else { return false }
        defer { IOObjectRelease(iterator) }
        while true {
            let item = IOIteratorNext(iterator)
            guard item != 0 else { return false }
            defer { IOObjectRelease(item) }
            let name = IORegistryEntryCreateCFProperty(item, "USB Product Name" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String
            if name?.localizedCaseInsensitiveContains("iPhone") == true { return true }
        }
    }
    static func battery(_ text: String) -> Int? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let number = Int(value.hasSuffix("%") ? String(value.dropLast()) : value), (0...100).contains(number) else { return nil }
        return number
    }
}
@MainActor
final class Phone: ObservableObject {
    static let shared = Phone()
    @Published var connected = false
    @Published var reading = "Optional · import an iPhone battery file"
    @Published var path = UserDefaults.standard.url(forKey: "phoneBatteryFile")
    func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText]
        panel.message = "Select the text file saved by your iPhone battery shortcut."
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { [weak self] result in
            guard result == .OK else { return }
            self?.set(panel.url)
        }
    }
    func set(_ url: URL?) {
        path = url
        UserDefaults.standard.set(url, forKey:"phoneBatteryFile")
        refresh()
    }
    func refresh() {
        connected = PhoneStatus.usbConnected()
        guard let path else { reading = "Optional · import an iPhone battery file"; return }
        Task {
            let sample = await Task.detached(priority:.utility) { () -> (Int, Date)? in
                guard let info = try? path.resourceValues(forKeys: [.fileSizeKey,.contentModificationDateKey]),
                      let size = info.fileSize, size < 128, let date = info.contentModificationDate,
                      let text = try? String(contentsOf:path,encoding:.utf8), let level = PhoneStatus.battery(text) else { return nil }
                return (level,date)
            }.value
            guard path == self.path else { return }
            if let (level,date) = sample {
                reading = "\(level)% · Updated " + date.formatted(date:.abbreviated,time:.shortened)
            } else { reading = "No reading · expected 0–100 in a .txt file" }
        }
    }
}
struct PhoneStrip: View {
    @ObservedObject var model = Phone.shared
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Label(model.connected ? "iPhone connected via USB" : "No iPhone detected via USB", systemImage: "iphone").font(.headline)
            Text(model.reading).font(.caption).foregroundStyle(.secondary)
            HStack {
                Button("Battery file…") { model.choose() }
                Button("Refresh") { model.refresh() }
                if model.path != nil { Button("Forget") { model.set(nil) } }
            }.buttonStyle(.bordered)
        }.onAppear { model.refresh() }
    }
}
