import AVFoundation
import StationCore

/// Plays the radio log aloud. Recordings are stored in the app; static and fading are added as each call plays.
/// Nothing is ever transmitted.
@MainActor
final class RadioVoice {
    /// Made at the first call, because reaching for the speaker can hold up the app's start.
    private lazy var engine: AVAudioEngine = {
        let e = AVAudioEngine(); e.attach(player); e.connect(player, to: e.mainMixerNode, format: format); return e
    }()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: RadioSound.sampleRate, channels: 1)!
    private var queue: [Message] = [], playing: Message?, turn = 0
    var volume = 0.8 { didSet { if isReady { engine.mainMixerNode.outputVolume = Float(volume * volume) } } }
    var squelch = 0.25
    /// Called when a call starts (with its message) and when the radio goes quiet (nil).
    var onChange: (Message?) -> Void = { _ in }
    private(set) var isReady = false

    private let load: @Sendable (String) -> [Float]?

    init(load: @escaping @Sendable (String) -> [Float]? = { RadioVoice.recording($0) }) {
        self.load = load
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.stop() } }
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.speakerChanged() } }
    }
    /// Headphones came or went, which stops the engine. Say the interrupted call again.
    private func speakerChanged() {
        guard isReady, !engine.isRunning, let now = playing else { return }
        let rest = [now] + queue; stop(); say(rest)
    }

    /// False in a public build, which has no recordings. The game then plays in text.
    nonisolated static var hasRecordings: Bool { Bundle.main.url(forResource: Script.recordings.first?.name, withExtension: "m4a") != nil }

    private func start() -> Bool {
        if engine.isRunning { return true }
        do {
            // Playback, so the radio is heard with the ring switch off. The VOL knob turns it down.
            try AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers); try AVAudioSession.sharedInstance().setActive(true)
            try engine.start(); engine.mainMixerNode.outputVolume = Float(volume * volume); isReady = true
        } catch { print("Radio audio is unavailable: \(error)"); return false }
        return true
    }

    func say(_ messages: [Message]) {
        queue += messages.filter { !$0.speaker.isSilent }
        if queue.count > 4 { queue.removeFirst(queue.count - 4) }     // when time runs fast, only the latest calls matter
        if playing == nil { next() }
    }
    func stop() { turn += 1; queue = []; playing = nil; if isReady { player.stop() }; onChange(nil) }

    private func next() {
        guard !queue.isEmpty else { playing = nil; onChange(nil); return }
        let m = queue.removeFirst()
        playing = m; turn += 1; let mine = turn
        let level = squelch, load = load
        onChange(m)
        Task.detached(priority: .userInitiated) {
            let samples = Self.sound(for: m, squelch: level, load: load)
            await MainActor.run { [weak self] in
                guard let self, self.turn == mine else { return }
                guard let samples, self.start(), let b = Self.buffer(samples, self.format) else { self.playing = nil; self.next(); return }
                self.player.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                    Task { @MainActor in guard let self, self.turn == mine else { return }; try? await Task.sleep(for: .milliseconds(250)); guard self.turn == mine else { return }; self.next() }
                }
                self.player.play()
            }
        }
    }

    nonisolated static func buffer(_ s: [Float], _ f: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard !s.isEmpty, let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(s.count)) else { return nil }
        b.frameLength = b.frameCapacity; s.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: s.count) }
        return b
    }
    /// The finished sound of one message, or nil if any of its recordings are missing. Lessons have numbers below zero.
    nonisolated static func sound(for m: Message, squelch: Double, load: (String) -> [Float]? = RadioVoice.recording) -> [Float]? {
        var pieces: [[[Float]]] = []
        for p in m.pieces {
            var clips: [[Float]] = []
            for name in Script.clips(m.speaker, p) { guard let c = load(name) else { return nil }; clips.append(c) }
            pieces.append(clips)
        }
        return RadioSound.render(.init(pieces: pieces, lost: Set(m.lost), quality: m.quality, squelch: squelch, isPhone: m.speaker.isPhone, isOurs: m.speaker == .station, isInRoom: m.speaker == .instructor, seed: UInt64(bitPattern: Int64(m.id)) &* 977 &+ 5))
    }
    nonisolated static func recording(_ name: String) -> [Float]? { Bundle.main.url(forResource: name, withExtension: "m4a").flatMap(samples) }
    nonisolated static func samples(_ url: URL) -> [Float]? {
        guard let f = try? AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false), f.length > 0,
              let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil else { return nil }
        return Array(UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength)))
    }
}
