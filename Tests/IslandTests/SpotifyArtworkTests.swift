import Foundation

@main struct SpotifyArtworkTests {
    static func main() {
        let id = "0123456789ABCDEFGHIJKL"
        precondition(SpotifyArtwork.trackID("spotify:track:" + id) == id)
        precondition(SpotifyArtwork.trackID(id) == id)
        for bad in ["spotify:local:artist:album:title:90", "spotify:episode:" + id, "short", id + "?"] {
            precondition(SpotifyArtwork.trackID(bad) == nil)
        }
        for host in ["image-cdn-fa.spotifycdn.com", "image-cdn-ak.spotifycdn.com", "i.scdn.co"] {
            precondition(SpotifyArtwork.imageURL("https://" + host + "/image/id") != nil)
        }
        for bad in ["http://i.scdn.co/test", "https://notspotifycdn.com/image", "https://i.scdn.co@localhost/x",
                    "https://image-cdn-fa.spotifycdn.com.evil.example/test", "file:///image"] {
            precondition(SpotifyArtwork.imageURL(bad) == nil)
        }
        print("PASS: Spotify track identifiers and artwork CDN validation")
    }
}
