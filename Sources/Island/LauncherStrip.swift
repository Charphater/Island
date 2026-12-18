import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class Pins: ObservableObject {
    static let shared = Pins()
    @Published var urls = (UserDefaults.standard.stringArray(forKey: "LaunchPins") ?? []).compactMap(URL.init(string:)) {
        didSet { UserDefaults.standard.set(urls.map(\.absoluteString), forKey: "LaunchPins") }
    }
    @Published var prompt = "Quick launch"
    func add(_ url: URL) {
        guard !urls.contains(url), urls.count < 12 else { prompt = urls.contains(url) ? "Already pinned" : "Remove a pin first"; return }
        urls.append(url)
        prompt = "Quick launch"
    }
    func choose() {
        let picker = NSOpenPanel()
        picker.directoryURL = URL(fileURLWithPath: "/Applications")
        picker.allowedContentTypes = [.applicationBundle]
        picker.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        picker.begin { [weak self] result in
            if result == .OK, let url = picker.url { self?.add(url) }
        }
    }
    func paste() {
        guard let value = NSPasteboard.general.string(forType:.string), let url = URL(string: value.trimmingCharacters(in:.whitespacesAndNewlines)),
              url.scheme == "https", url.host != nil, url.user == nil, url.password == nil else { prompt = "Copy an HTTPS link"; return }
        add(url)
    }
}
struct LauncherStrip: View {
    @ObservedObject var model = Pins.shared
    var body: some View {
        VStack(spacing: 7) {
            HStack {
                Text(model.prompt).font(.headline).lineLimit(1)
                Spacer()
                Button("+ App") { model.choose() }
                Button("+ Paste URL") { model.paste() }
            }.buttonStyle(.bordered)
            if model.urls.isEmpty { Text("Pin apps and websites here.").foregroundStyle(.secondary) }
            else {
                ScrollView(.horizontal, showsIndicators:false) {
                    HStack {
                        ForEach(model.urls, id: \.self) { url in
                            let label = url.isFileURL ? url.deletingPathExtension().lastPathComponent : url.host ?? ""
                            Button {
                                if !NSWorkspace.shared.open(url) { model.prompt = "Unavailable" }
                            } label: {
                                VStack(spacing: 2) {
                                    if url.isFileURL { Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 30,height: 30) }
                                    else { Image(systemName: "globe").font(.title2).frame(height: 30) }
                                    Text(label).lineLimit(1).font(.caption2)
                                }.frame(width: 60)
                            }.help(label).contextMenu {
                                Button("Unpin") { model.urls.removeAll { $0 == url } }
                            }
                        }
                    }
                }
            }
        }
    }
}
