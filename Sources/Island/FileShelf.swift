import AppKit

@MainActor
final class FileShelf: ObservableObject {
    @Published private(set) var files: [URL]
    @Published var targeted = false
    private let defaults: UserDefaults
    private let key = "ShelfPaths"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        files = (defaults.stringArray(forKey: key) ?? []).map { URL(fileURLWithPath: $0) }
    }

    func accept(_ board: NSPasteboard) -> Bool {
        let urls = (board.pasteboardItems ?? []).compactMap { item -> URL? in
            guard let raw = item.string(forType: .fileURL), let url = URL(string: raw),
                  url.isFileURL, url.path.hasPrefix("/") else { return nil }
            return url
        }
        var seen = Set(files.map(\.path))
        let additions = urls.map(\.standardizedFileURL).filter {
            $0.isFileURL && seen.insert($0.path).inserted
        }
        if !additions.isEmpty {
            files.insert(contentsOf: additions, at: 0)
            defaults.set(files.map(\.path), forKey: key)
        }
        return !urls.isEmpty
    }

    func remove(_ file: URL) {
        files.removeAll { $0 == file }
        defaults.set(files.map(\.path), forKey: key)
    }
}
