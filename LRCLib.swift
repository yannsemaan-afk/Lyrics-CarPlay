import Foundation

struct LyricLine {
    let time: TimeInterval
    let text: String
}

/// Free synced-lyrics source (https://lrclib.net). Fine for personal use.
enum LRCLib {
    private struct Record: Decodable {
        let duration: Double?
        let syncedLyrics: String?
        let instrumental: Bool?
    }

    static func syncedLyrics(for np: NowPlaying) async -> [LyricLine]? {
        let durationSec = Double(np.durationMs) / 1000

        // 1. Exact match (fast, most accurate)
        var get = URLComponents(string: "https://lrclib.net/api/get")!
        get.queryItems = [
            URLQueryItem(name: "track_name", value: np.title),
            URLQueryItem(name: "artist_name", value: np.primaryArtist),
            URLQueryItem(name: "album_name", value: np.album),
            URLQueryItem(name: "duration", value: String(Int(durationSec.rounded()))),
        ]
        if let rec: Record = await fetch(get.url!),
           let synced = rec.syncedLyrics, !synced.isEmpty {
            return parse(synced)
        }

        // 2. Looser search, pick the closest duration that has synced lyrics
        var search = URLComponents(string: "https://lrclib.net/api/search")!
        search.queryItems = [
            URLQueryItem(name: "track_name", value: cleaned(np.title)),
            URLQueryItem(name: "artist_name", value: np.primaryArtist),
        ]
        if let results: [Record] = await fetch(search.url!) {
            let best = results
                .filter { ($0.syncedLyrics ?? "").isEmpty == false }
                .min { abs(($0.duration ?? 0) - durationSec) < abs(($1.duration ?? 0) - durationSec) }
            if let best, abs((best.duration ?? durationSec) - durationSec) < 8, let synced = best.syncedLyrics {
                return parse(synced)
            }
        }
        return nil
    }

    /// Strips things like " - Remastered 2011" or " (feat. X)" for the fallback search.
    private static func cleaned(_ title: String) -> String {
        var t = title
        if let r = t.range(of: " - ") { t = String(t[..<r.lowerBound]) }
        if let r = t.range(of: " (feat", options: .caseInsensitive) { t = String(t[..<r.lowerBound]) }
        return t
    }

    private static func fetch<T: Decodable>(_ url: URL) async -> T? {
        var req = URLRequest(url: url)
        req.setValue("CarLyrics/1.0 (personal project)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 10
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    /// Parses LRC text like "[01:23.45] some line".
    static func parse(_ lrc: String) -> [LyricLine] {
        let regex = try! NSRegularExpression(pattern: #"\[(\d+):(\d+(?:\.\d+)?)\]"#)
        var lines: [LyricLine] = []
        for raw in lrc.components(separatedBy: .newlines) {
            let ns = raw as NSString
            let matches = regex.matches(in: raw, range: NSRange(location: 0, length: ns.length))
            guard let last = matches.last else { continue }
            let text = ns.substring(from: last.range.location + last.range.length)
                .trimmingCharacters(in: .whitespaces)
            for m in matches {
                let minutes = Double(ns.substring(with: m.range(at: 1))) ?? 0
                let seconds = Double(ns.substring(with: m.range(at: 2))) ?? 0
                lines.append(LyricLine(time: minutes * 60 + seconds, text: text.isEmpty ? "♪" : text))
            }
        }
        return lines.sorted { $0.time < $1.time }
    }
}
