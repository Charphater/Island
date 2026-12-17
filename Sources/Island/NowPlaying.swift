import AppKit
import SwiftUI

enum Player: String, CaseIterable {
    case spotify = "Spotify", music = "Music"
    var id: String { self == .spotify ? "com.spotify.client" : "com.apple.Music" }
    var event: String { self == .spotify ? "com.spotify.client.PlaybackStateChanged" : "com.apple.Music.playerInfo" }
    var running: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty }
    func script(_ command: String) -> String {
        let artwork = self == .spotify ? "artwork url of current track" : "raw data of artwork 1 of current track"
        return """
        if application id "\(id)" is running then
            tell application id "\(id)"
                \(command)
                if player state is stopped then return {}
                set cover to ""
                set trackKey to ""
                try
                    set trackKey to id of current track
                end try
                try
                    set cover to \(artwork)
                end try
                return {name of current track, artist of current track, player state is playing, cover, trackKey}
            end tell
        end if
        return {}
        """
    }
}

@MainActor
final class NowPlaying: NSObject, ObservableObject {
    @Published var player: Player?
    @Published var title = ""
    @Published var artist = ""
    @Published var playing = false
    @Published var cover: NSImage?
    @Published var status = ""
    private var generation = 0
    private var spotifyID: String?
    private var artworkTask: Task<Void, Never>?
    private let artworkCache = NSCache<NSString, NSImage>()

    private func resetCover() {
        artworkTask?.cancel()
        artworkTask = nil
        spotifyID = nil
        cover = nil
    }

    private func loadSpotifyCover(id: String?, url: URL? = nil) {
        if let id, id != spotifyID { resetCover(); spotifyID = id }
        let track = spotifyID
        guard cover == nil, url != nil || track != nil else { return }
        if let track, let cached = artworkCache.object(forKey: track as NSString) {
            cover = cached
            return
        }
        // A pause or duplicate event must not discard an in-flight image.
        if artworkTask != nil && url == nil { return }
        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            var image: NSImage?
            if let url, let data = try? await SpotifyArtwork.direct(url) { image = NSImage(data: data) }
            if image == nil, !Task.isCancelled, let track,
               let data = try? await SpotifyArtwork.thumbnail(for: track) { image = NSImage(data: data) }
            guard !Task.isCancelled, let self, self.spotifyID == track else { return }
            self.artworkTask = nil
            if let image, let track { self.artworkCache.setObject(image, forKey: track as NSString) }
            self.cover = image
        }
    }

    private var connected = Set<Player>()
    private let queue = DispatchQueue(label: "Island.Playback")
    override init() {
        super.init()
        artworkCache.countLimit = 12
        for p in Player.allCases {
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(update(_:)),
                name: Notification.Name(p.event), object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(cleanup),
            name: NSWorkspace.didTerminateApplicationNotification, object: nil)
    }
    @objc private func cleanup() {
        if let player, !player.running { clear() }
    }
    private func clear() {
        generation += 1
        player = nil
        title = ""; artist = ""; resetCover(); playing = false; status = ""
    }
    @objc private func update(_ note: Notification) {
        guard let p = Player.allCases.first(where: { $0.event == note.name.rawValue }),
              let data = note.userInfo, let state = data["Player State"] as? String,
              p.running, state == "Playing" || player == p else { return }
        if state == "Stopped" { clear(); return }
        // The player may send the new track before the skip command returns.
        // Prefer that notification over the command's potentially stale snapshot.
        generation += 1
        let name = data["Name"] as? String ?? title
        let performer = data["Artist"] as? String ?? artist
        if player != p || title != name || artist != performer { resetCover() }
        player = p
        playing = state == "Playing"
        title = name
        artist = performer
        status = ""
        if p == .spotify, let id = SpotifyArtwork.trackID(data["Track ID"] as? String) {
            loadSpotifyCover(id: id)
        } else if connected.contains(p) {
            run(p)
        }
    }
    func run(_ p: Player, _ command: String = "") {
        guard p.running else { status = "Open \(p.rawValue) first"; return }
        generation += 1
        let token = generation
        let source = p.script(command)
        status = "Connecting…"
        queue.async {
            var error: NSDictionary?
            let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
            let denied = error?["NSAppleScriptErrorNumber"] as? Int == -1743
            let failed = error != nil || result == nil
            let name = result?.atIndex(1)?.stringValue
            let artist = result?.atIndex(2)?.stringValue ?? ""
            let playing = result?.atIndex(3)?.booleanValue ?? false
            let art = result?.atIndex(4)
            let bytes = p == .music ? art?.data : nil
            let url = p == .spotify ? SpotifyArtwork.imageURL(art?.stringValue) : nil
            let id = p == .spotify ? SpotifyArtwork.trackID(result?.atIndex(5)?.stringValue) : nil
            DispatchQueue.main.async {
                if !failed { self.connected.insert(p) }
                guard self.generation == token else { return }
                if failed {
                    self.connected.remove(p)
                    self.status = denied ? "Allow \(p.rawValue) in Automation" : "Start a track in \(p.rawValue)"
                    return
                }
                guard let name else { self.clear(); self.status = "Start a track in \(p.rawValue)"; return }
                if self.player != p || self.title != name || self.artist != artist { self.resetCover() }
                self.player = p
                self.title = name; self.artist = artist; self.playing = playing
                self.status = ""
                if p == .spotify {
                    self.loadSpotifyCover(id: id, url: url)
                } else {
                    self.cover = bytes.flatMap(NSImage.init(data:))
                }
            }
        }
    }
}

struct PlaybackStrip: View {
    @ObservedObject var media: NowPlaying
    var body: some View {
        if let player = media.player {
            HStack(spacing: 16) {
                Button { media.run(player) } label: {
                    Group {
                        if let image = media.cover { Image(nsImage: image).resizable().scaledToFill() }
                        else { Image(systemName: "music.note").font(.largeTitle).foregroundStyle(.pink) }
                    }.frame(width: 86, height: 86)
                        .background(.white.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }.buttonStyle(.plain).help("Load artwork from " + player.rawValue)
                VStack(alignment: .leading, spacing: 3) {
                    Text(media.title.isEmpty ? player.rawValue : media.title).font(.system(size: 17, weight: .semibold))
                    Text(media.status.isEmpty ? media.artist : media.status).font(.system(size: 14)).foregroundStyle(.secondary)
                    HStack(spacing: 22) {
                        ActionChip(title: "Previous", icon: "backward.fill") { media.run(player, "previous track") }
                        ActionChip(title: media.playing ? "Pause" : "Play", icon: media.playing ? "pause.fill" : "play.fill", accent: true) { media.run(player, "playpause") }
                        ActionChip(title: "Next", icon: "forward.fill") { media.run(player, "next track") }
                    }.padding(.top, 5)
                }.lineLimit(1).help(media.title + " · " + media.artist)
                Spacer(minLength: 0)
            }
        } else {
            VStack(spacing: 12) {
                Text(media.status.isEmpty ? "Choose a player" : media.status)
                    .font(.system(size: 15, weight: .medium)).lineLimit(1)
                HStack(spacing: 10) {
                    ForEach(Player.allCases, id: \.self) { p in
                        Button { media.run(p) } label: {
                            HStack(spacing: 7) {
                                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: p.id) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                        .resizable().frame(width: 34, height: 34)
                                }
                                Text(p == .music ? "Apple Music" : p.rawValue).font(.system(size: 14, weight: .medium))
                            }.frame(maxWidth: .infinity, minHeight: 50)
                                .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
