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
    private var queue: [Message] = [], playing: Message?, turn = 0, attempt = 0
    /// The words of the call being heard, and when each is said.
    private var script: [(text: String, start: Double)] = [], began: Date?
    /// How many words of this call have been said, for the log to follow. Zero until its sound starts.
    var wordsSaid: Int {
        guard let began else { return 0 }
        let t = Date().timeIntervalSince(began) - AVAudioSession.sharedInstance().outputLatency
        return script.prefix { $0.start <= t + 0.08 }.count
    }
    var waiting: [Int] { queue.map(\.id) }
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
        if isReady, engine.isRunning { return true }
        do {
            // Playback, so the radio is heard with the ring switch off. The VOL knob turns it down.
            // This comes before the engine is made, because changing it afterward can stop an engine that has just started.
            try AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers); try AVAudioSession.sharedInstance().setActive(true)
            try engine.start(); engine.mainMixerNode.outputVolume = Float(volume * volume); isReady = true
        } catch { print("Radio audio is unavailable: \(error)"); return false }
        return true
    }

    func say(_ messages: [Message]) {
        queue += messages.filter { !$0.speaker.isSilent }
        if queue.count > 8 { queue.removeFirst(queue.count - 8) }     // when time runs fast, only the latest calls matter
        if playing == nil { next() }
    }
    /// Calls nobody has heard to the end, starting with the one being heard.
    var unheard: [Message] { (playing.map { [$0] } ?? []) + queue }
    /// Cuts this call short and goes on to the next.
    func skip() { guard playing != nil else { return }; if isReady { player.stop() }; next() }
    func stop() { turn += 1; queue = []; playing = nil; began = nil; script = []; if isReady { player.stop() }; onChange(nil) }

    private func next() {
        began = nil; script = []
        guard !queue.isEmpty else { turn += 1; playing = nil; onChange(nil); return }       // the last call's clock is off too
        let m = queue.removeFirst()
        playing = m; turn += 1; let mine = turn
        let level = squelch, load = load
        onChange(m)
        Task.detached(priority: .userInitiated) {
            let clips = Self.clips(for: m, load: load), samples = clips.map { Self.sound(for: m, clips: $0, squelch: level) }
            let words = m.words(clips: (clips ?? []).map { $0.map(\.count) })
            await MainActor.run { [weak self] in
                guard let self, self.turn == mine else { return }
                guard let samples, self.start(), let b = Self.buffer(samples, self.format) else { self.playing = nil; self.next(); return }
                self.script = words; self.play(b, mine); self.watch(b, mine)
            }
        }
    }
    private func play(_ b: AVAudioPCMBuffer, _ mine: Int) {
        player.stop()       // one left over from a stopped engine would stay silent
        attempt += 1; let this = attempt
        player.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.turn == mine, self.attempt == this else { return }
                try? await Task.sleep(for: .milliseconds(250))
                guard self.turn == mine, self.attempt == this else { return }; self.next()
            }
        }
        player.play(); began = Date()
    }
    /// The phone does not always say that a call has ended, or that its sound never began. One lost report must not hold up
    /// every call after it, as it could in builds 2 to 4. So check that the sound is moving, and move on by the clock.
    private func watch(_ b: AVAudioPCMBuffer, _ mine: Int) {
        let length = Double(b.frameLength) / RadioSound.sampleRate
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard let self, self.turn == mine else { return }
            if !self.isSounding { self.engine.stop(); if self.start() { self.play(b, mine) } }
            try? await Task.sleep(for: .seconds(length + 1.2))
            guard self.turn == mine else { return }; self.next()
        }
    }
    private var isSounding: Bool {
        guard engine.isRunning, let t = player.lastRenderTime, let p = player.playerTime(forNodeTime: t) else { return false }
        return p.sampleTime > 0
    }

    nonisolated static func buffer(_ s: [Float], _ f: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard !s.isEmpty, let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(s.count)) else { return nil }
        b.frameLength = b.frameCapacity; s.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: s.count) }
        return b
    }
    /// The finished sound of one message, or nil if any of its recordings are missing. Lessons have numbers below zero.
    nonisolated static func sound(for m: Message, squelch: Double, load: (String) -> [Float]? = RadioVoice.recording) -> [Float]? {
        clips(for: m, load: load).map { sound(for: m, clips: $0, squelch: squelch) }
    }
    nonisolated static func clips(for m: Message, load: (String) -> [Float]?) -> [[[Float]]]? {
        var pieces: [[[Float]]] = []
        for p in m.pieces {
            var clips: [[Float]] = []
            for name in Script.clips(m.speaker, p) { guard let c = load(name) else { return nil }; clips.append(c) }
            pieces.append(clips)
        }
        return pieces
    }
    nonisolated static func sound(for m: Message, clips: [[[Float]]], squelch: Double) -> [Float] {
        RadioSound.render(.init(pieces: clips, lost: Set(m.lost), quality: m.quality, squelch: squelch, isPhone: m.speaker.isPhone, isOurs: m.speaker == .station, isInRoom: m.speaker == .instructor, seed: UInt64(bitPattern: Int64(m.id)) &* 977 &+ 5))
    }
    nonisolated static func recording(_ name: String) -> [Float]? { Bundle.main.url(forResource: name, withExtension: "m4a").flatMap(samples) }
    nonisolated static func samples(_ url: URL) -> [Float]? {
        guard let f = try? AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false), f.length > 0,
              let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil else { return nil }
        return Array(UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength)))
    }
}
