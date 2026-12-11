import Foundation

struct NowPlaying: Equatable {
    let id: String
    let title: String
    let artist: String        // all artists, for display
    let primaryArtist: String // first artist, for lyrics lookup
    let album: String
    let durationMs: Int
    let progressMs: Int
    let isPlaying: Bool
}

enum SpotifyAPIError: Error {
    case unauthorized
    case rateLimited(retryAfter: TimeInterval)
}

enum SpotifyAPI {
    /// Returns what's playing on your Spotify account right now, or nil if nothing (or a podcast/ad).
    static func currentlyPlaying(token: String) async throws -> NowPlaying? {
        var req = URLRequest(url: URL(string: "https://api.spotify.com/v1/me/player/currently-playing")!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 8

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { return nil }

        switch http.statusCode {
        case 200: break
        case 204: return nil // nothing playing
        case 401: throw SpotifyAPIError.unauthorized
        case 429:
            let retry = TimeInterval(http.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 10
            throw SpotifyAPIError.rateLimited(retryAfter: retry)
        default: return nil
        }

        struct Response: Decodable {
            struct Item: Decodable {
                struct Artist: Decodable { let name: String }
                struct Album: Decodable { let name: String }
                let id: String?
                let name: String
                let duration_ms: Int
                let artists: [Artist]?
                let album: Album?
            }
            let progress_ms: Int?
            let is_playing: Bool
            let item: Item?
        }

        let r = try JSONDecoder().decode(Response.self, from: data)
        guard let item = r.item else { return nil }
        let artists = item.artists?.map(\.name) ?? []
        return NowPlaying(
            id: item.id ?? "\(item.name)-\(item.duration_ms)",
            title: item.name,
            artist: artists.joined(separator: ", "),
            primaryArtist: artists.first ?? "",
            album: item.album?.name ?? "",
            durationMs: item.duration_ms,
            progressMs: r.progress_ms ?? 0,
            isPlaying: r.is_playing
        )
    }
}
