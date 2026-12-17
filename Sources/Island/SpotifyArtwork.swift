import Foundation

enum SpotifyArtwork {
    static func trackID(_ value: String?) -> String? {
        guard let value else { return nil }
        let prefix = "spotify:track:"
        let id = value.hasPrefix(prefix) ? String(value.dropFirst(prefix.count)) : value
        guard id.utf8.count == 22, id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return id
    }

    static func imageURL(_ value: String?) -> URL? {
        guard let value, let url = URL(string: value), url.scheme == "https",
              let host = url.host?.lowercased(), url.user == nil, url.password == nil, url.port == nil,
              host == "i.scdn.co" || host.hasSuffix(".spotifycdn.com") else { return nil }
        return url
    }

    private struct Embed: Decodable { let thumbnail_url: String }

    private static func fetch(_ url: URL) async throws -> Data {
        let request = URLRequest(url: url, timeoutInterval: 5)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    // Only send the public track identifier to Spotify. Local files stay local.
    static func thumbnail(for track: String) async throws -> Data {
        guard let id = trackID(track),
              let endpoint = URL(string: "https://open.spotify.com/oembed?url=https://open.spotify.com/track/\(id)")
        else { throw URLError(.badURL) }
        let bytes = try await fetch(endpoint)
        let embed = try JSONDecoder().decode(Embed.self, from: bytes)
        guard let image = imageURL(embed.thumbnail_url) else { throw URLError(.badURL) }
        try Task.checkCancellation()
        return try await fetch(image)
    }

    static func direct(_ url: URL) async throws -> Data {
        guard let image = imageURL(url.absoluteString) else { throw URLError(.badURL) }
        return try await fetch(image)
    }
}
