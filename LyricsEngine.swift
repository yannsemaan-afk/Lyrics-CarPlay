import ActivityKit
import Combine
import Foundation

/// Polls Spotify, finds synced lyrics, and keeps the Live Activity on the current line.
@MainActor
final class LyricsEngine: ObservableObject {
    let auth = SpotifyAuth()

    @Published private(set) var running = false
    @Published private(set) var status = "Idle"
    @Published private(set) var currentLine = ""
    @Published private(set) var nextLine = ""
    @Published private(set) var nowPlaying: NowPlaying?

    /// Seconds to show lines early (positive) or late (negative). Tweak if lyrics feel off.
    @Published var offset: Double = UserDefaults.standard.object(forKey: "offset") as? Double ?? 0.3 {
        didSet { UserDefaults.standard.set(offset, forKey: "offset") }
    }

    private let keepAlive = KeepAlive()
    private var activity: Activity<LyricsAttributes>?
    private var loop: Task<Void, Never>?
    private var authForwarder: AnyCancellable?

    private var lyrics: [LyricLine] = []
    private var lyricsRequestedFor: String?
    private var lyricsLoadedFor: String?
    private var lastSync = Date.distantPast
    private var nextSyncAllowed = Date.distantPast
    private var syncedProgress: TimeInterval = 0
    private var syncedAt = Date()
    private var lastState: LyricsAttributes.ContentState?

    private let syncInterval: TimeInterval = 3

    init() {
        // Let views that watch the engine also refresh when sign-in state changes.
        authForwarder = auth.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
    }

    // MARK: Start / stop

    func start() {
        guard !running else { return }
        do { try keepAlive.start() } catch {
            status = "Couldn't start background audio: \(error.localizedDescription)"
        }
        running = true
        status = "Running"

        Task {
            // Clear any Live Activity left over from a previous run.
            for old in Activity<LyricsAttributes>.activities {
                await old.end(nil, dismissalPolicy: .immediate)
            }
            startActivity(state(line: "Waiting for Spotify…", next: ""))
        }

        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
        keepAlive.stop()
        let a = activity
        activity = nil
        lastState = nil
        Task { await a?.end(nil, dismissalPolicy: .immediate) }
        running = false
        status = "Stopped"
    }

    // MARK: Loop

    private func tick() async {
        if Date().timeIntervalSince(lastSync) >= syncInterval, Date() >= nextSyncAllowed {
            await sync()
        }

        guard let np = nowPlaying else {
            push(state(line: "Nothing playing on Spotify", next: ""))
            return
        }
        guard lyricsLoadedFor == np.id else {
            push(state(line: "Loading lyrics…", next: ""))
            return
        }
        guard !lyrics.isEmpty else {
            push(state(line: "No synced lyrics for this song", next: ""))
            return
        }

        let progress = np.isPlaying
            ? syncedProgress + Date().timeIntervalSince(syncedAt)
            : syncedProgress
        let t = progress + offset

        let idx = lyrics.lastIndex { $0.time <= t }
        let line = idx.map { lyrics[$0].text } ?? "♪"
        let nextIdx = (idx ?? -1) + 1
        let next = nextIdx < lyrics.count ? lyrics[nextIdx].text : ""
        push(state(line: line, next: next))
    }

    private func sync() async {
        lastSync = Date()
        do {
            let token = try await auth.validToken()
            let sent = Date()
            let np = try await SpotifyAPI.currentlyPlaying(token: token)
            let received = Date()

            nowPlaying = np
            guard let np else { return }

            // Assume Spotify measured progress halfway through the round trip.
            syncedProgress = Double(np.progressMs) / 1000
            syncedAt = sent.addingTimeInterval(received.timeIntervalSince(sent) / 2)
            status = "Running"

            if np.id != lyricsRequestedFor {
                lyricsRequestedFor = np.id
                lyrics = []
                lyricsLoadedFor = nil
                let found = await LRCLib.syncedLyrics(for: np)
                if nowPlaying?.id == np.id {
                    lyrics = found ?? []
                    lyricsLoadedFor = np.id
                }
            }
        } catch SpotifyAPIError.unauthorized {
            auth.invalidateAccessToken()
        } catch SpotifyAPIError.rateLimited(let retryAfter) {
            nextSyncAllowed = Date().addingTimeInterval(retryAfter)
            status = "Spotify rate limit, waiting \(Int(retryAfter))s"
        } catch {
            status = "Sync problem: \(error.localizedDescription)"
        }
    }

    // MARK: Live Activity

    private func state(line: String, next: String) -> LyricsAttributes.ContentState {
        LyricsAttributes.ContentState(
            line: line,
            nextLine: next,
            title: nowPlaying?.title ?? "",
            artist: nowPlaying?.artist ?? ""
        )
    }

    private func startActivity(_ s: LyricsAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            status = "Live Activities are turned off for Car Lyrics in Settings"
            return
        }
        do {
            activity = try Activity.request(
                attributes: LyricsAttributes(),
                content: ActivityContent(state: s, staleDate: nil),
                pushType: nil
            )
            lastState = s
        } catch {
            status = "Couldn't start Live Activity: \(error.localizedDescription)"
        }
    }

    private func push(_ s: LyricsAttributes.ContentState) {
        currentLine = s.line
        nextLine = s.nextLine
        guard s != lastState, let activity else { return }
        lastState = s
        Task { await activity.update(ActivityContent(state: s, staleDate: nil)) }
    }
}
