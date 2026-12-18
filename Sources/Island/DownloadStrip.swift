import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class Transfer: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let shared = Transfer()
    @Published var task: URLSessionDownloadTask?
    @Published var progress: Double?
    @Published var label = "Paste an HTTPS download link"
    @Published var saved: URL?
    private var destination: URL?
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()
    func paste() {
        guard let value = NSPasteboard.general.string(forType: .string),
              let url = URL(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "https", let host = url.host, url.user == nil, url.password == nil else {
            label = "Copy an HTTPS link first"; return
        }
        let dialog = NSSavePanel()
        dialog.message = "Download from \(host)"
        dialog.nameFieldStringValue = url.lastPathComponent.isEmpty ? "Download" : url.lastPathComponent
        dialog.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        NSApp.activate(ignoringOtherApps: true)
        dialog.begin { [weak self] result in
            guard let self, result == .OK, let file = dialog.url, self.task == nil else { return }
            if FileManager.default.fileExists(atPath: file.path) { self.label = "Choose a new file name"; return }
            self.saved = nil
            self.destination = file
            self.progress = nil
            self.label = file.lastPathComponent
            self.task = self.session.downloadTask(with: url)
            self.task?.resume()
        }
    }
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten now: Int64, totalBytesExpectedToWrite total: Int64) {
        MainActor.assumeIsolated {
            guard task == downloadTask, total > 0 else { return }
            let value = min(1, Double(now) / Double(total))
            if value - (progress ?? -1) >= 0.01 { progress = value }
        }
    }
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        MainActor.assumeIsolated {
            guard task == downloadTask, let destination else { return }
            defer { task = nil }
            guard let response = downloadTask.response as? HTTPURLResponse,
                  response.url?.scheme == "https", (200...299).contains(response.statusCode) else { label = "Download failed"; return }
            do {
                try FileManager.default.moveItem(at: location, to: destination)
                saved = destination
                label = destination.lastPathComponent
                Headphones.shared.banner?(IslandNotice(title: "Download complete", detail: label, symbol: "arrow.down.circle.fill"))
            } catch { label = error.localizedDescription }
        }
    }
    nonisolated func urlSession(_ session: URLSession, task request: URLSessionTask, didCompleteWithError error: Error?) {
        MainActor.assumeIsolated {
            guard request == task, let error else { return }
            label = error.localizedDescription
            task = nil
        }
    }
}
struct DownloadStrip: View {
    @ObservedObject var model = Transfer.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(model.label, systemImage: "arrow.down.circle").font(.headline).lineLimit(1)
            if let task = model.task {
                HStack {
                    ProgressView(value: model.progress).progressViewStyle(.linear)
                    if let p = model.progress { Text("\(Int(p*100))%").monospacedDigit() }
                    Button("Cancel") { task.cancel() }
                }
            } else {
                HStack {
                    Button("Paste link") { model.paste() }
                    if let url = model.saved {
                        Button("Reveal") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                    }
                    Button("Downloads") { if let folder = FileManager.default.urls(for:.downloadsDirectory,in:.userDomainMask).first { NSWorkspace.shared.open(folder) } }
                }.buttonStyle(.bordered)
            }
        }
    }
}
