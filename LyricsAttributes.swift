import ActivityKit

/// Shared between the app (which starts/updates the Live Activity)
/// and the widget extension (which draws it on Lock Screen / CarPlay).
struct LyricsAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var line: String
        var nextLine: String
        var title: String
        var artist: String
    }
}
