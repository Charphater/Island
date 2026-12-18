import SwiftUI
import UniformTypeIdentifiers

struct LyricLine: Equatable {
    let time: Double
    let text: String
    static func parse(_ source: String) -> [Self] {
        var lines: [Self] = []
        var offset = 0.0
        for line in source.split(whereSeparator: \.isNewline) {
            var rest = line[...]
            var times = [Double]()
            while rest.first == "[", let end = rest.firstIndex(of: "]") {
                let tag = rest[rest.index(after: rest.startIndex)..<end]
                rest = rest[rest.index(after:end)...]
                let parts = tag.split(separator: ":")
                guard parts.count == 2, let seconds = Double(parts[1]), seconds.isFinite else { continue }
                if parts[0] == "offset" { offset = seconds / 1000; continue }
                guard let minutes = Int(parts[0]), minutes >= 0, (0..<60).contains(seconds) else { continue }
                times.append(Double(minutes)*60 + seconds)
            }
            for time in times { lines.append(Self(time: time, text: String(rest).trimmingCharacters(in:.whitespaces))) }
        }
        return lines.map { Self(time: $0.time - offset, text: $0.text) }.sorted { $0.time < $1.time }
    }
}

@MainActor
final class Lyrics: ObservableObject {
    static let shared = Lyrics()
    @Published var tracks: [String:[LyricLine]] = [:]
    @Published var status = "Choose a timed .lrc file for this song."
    func load(_ key: String) {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [UTType(filenameExtension:"lrc") ?? .plainText,.plainText]
        NSApp.activate(ignoringOtherApps:true)
        picker.begin { [weak self] result in
            guard result == .OK, let url = picker.url, let self else { return }
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 512000,
                  let source = try? String(contentsOf: url,encoding:.utf8) else { status = "Choose a small UTF-8 file."; return }
            let lines = LyricLine.parse(source)
            if lines.isEmpty { status = "No timed lyrics found."; return }
            tracks[key] = lines
            status = "Choose a timed .lrc file for this song."
        }
    }
    nonisolated static func position(_ player: Player) async -> Double? {
        await Task.detached(priority:.utility) {
            var error: NSDictionary?
            let script = "with timeout of 2 seconds\nif application id \"\(player.id)\" is running then tell application id \"\(player.id)\" to return player position\nend timeout"
            let result = NSAppleScript(source: script)?.executeAndReturnError(&error)
            return error == nil ? result?.doubleValue : nil
        }.value
    }
}

struct LyricsStrip: View {
    @ObservedObject var media: NowPlaying
    @ObservedObject var lyrics = Lyrics.shared
    @State private var position: Double?
    @State private var synced = Date()
    private var key: String { media.artist + "\n" + media.title }
    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text(media.title.isEmpty ? "Play a song first" : media.title).font(.caption).lineLimit(1)
                Spacer()
                Button("Load LRC") { lyrics.load(key) }.buttonStyle(.bordered).disabled(media.title.isEmpty)
            }
            if let lines = lyrics.tracks[key], let player = media.player {
                TimelineView(.periodic(from: .now, by: 0.2)) { tick in
                    let seconds = (position ?? 0) + (media.playing ? tick.date.timeIntervalSince(synced) : 0)
                    let index = lines.lastIndex { $0.time <= seconds } ?? -1
                    Text(position == nil ? "Waiting for player position…" : index < 0 ? "♪" : lines[index].text)
                        .font(.headline).lineLimit(2).multilineTextAlignment(.center)
                }.task(id: key + player.id + String(media.playing)) {
                    position = nil
                    while !Task.isCancelled {
                        let time = await Lyrics.position(player)
                        guard !Task.isCancelled else { break }
                        position = time
                        synced = Date()
                        guard time != nil, media.playing else { break }
                        do { try await Task.sleep(nanoseconds: 5_000_000_000) } catch { break }
                    }
                }
            } else { Text(lyrics.status).font(.callout).foregroundStyle(.secondary) }
        }
    }
}
