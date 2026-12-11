import AVFoundation

/// Plays silence (mixed with other audio, so Spotify keeps playing normally)
/// to keep the app running in the background, so it can update the Live Activity itself.
/// Fine for a personal sideloaded app; Apple would reject this on the App Store.
final class KeepAlive {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var configured = false
    private var interruptionObserver: NSObjectProtocol?

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)

        if !configured {
            let format = engine.mainMixerNode.outputFormat(forBus: 0)
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)

            // One second of silence, looped forever.
            let frames = AVAudioFrameCount(format.sampleRate)
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
            buffer.frameLength = frames
            if let channels = buffer.floatChannelData {
                for c in 0..<Int(format.channelCount) {
                    channels[c].update(repeating: 0, count: Int(frames))
                }
            }
            player.scheduleBuffer(buffer, at: nil, options: .loops)
            configured = true

            // Resume after phone calls / Siri etc.
            interruptionObserver = NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
            ) { [weak self] note in
                guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
                try? self?.resume()
            }
        }
        try resume()
    }

    private func resume() throws {
        try AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning { try engine.start() }
        if !player.isPlaying { player.play() }
    }

    func stop() {
        player.pause()
        engine.pause()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
