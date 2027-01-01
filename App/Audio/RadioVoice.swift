import AVFoundation
import StationCore

/// The phone's speaker, which other apps may be using. Tests put a pretend one in its place.
struct Speaker {
    /// Whether another app is playing music, a podcast or anything else.
    var othersPlay: () -> Bool
    /// Gets the speaker, alone (which pauses the others) or along with them.
    var open: (_ alone: Bool) throws -> Void
    /// Lets go of it. With `tellOthers`, the app that was paused goes on by itself. False when the phone wouldn't, as it can while the
    /// last sound is still leaving the speaker.
    var close: (_ tellOthers: Bool) -> Bool

    static let phone = Speaker(
        othersPlay: { AVAudioSession.sharedInstance().isOtherAudioPlaying },
        open: { alone in
            let s = AVAudioSession.sharedInstance()
            if alone { try? s.setActive(false) }        // so that taking it alone counts as a new claim
            try s.setCategory(.playback, options: alone ? [] : .mixWithOthers); try s.setActive(true)
        },
        close: { tell in
            do { try AVAudioSession.sharedInstance().setActive(false, options: tell ? .notifyOthersOnDeactivation : []); return true } catch { print("The speaker was not let go: \(error)"); return false }
        })
}

/// Plays the radio log aloud. Recordings are stored in the app; static and fading are added as each call plays.
/// Nothing is ever transmitted.
@MainActor
final class RadioVoice {
    /// Made at the first call, because reaching for the speaker can hold up the app's start.
    private lazy var engine: AVAudioEngine = {
        let e = AVAudioEngine(); for p in [player, hiss, horn] { e.attach(p); e.connect(p, to: e.mainMixerNode, format: format) }; return e
    }()
    private let player = AVAudioPlayerNode()
    /// The static of an open squelch between calls.
    private let hiss = AVAudioPlayerNode()
    /// The nearest lighthouse's fog horn, heard at the station between calls. It is never on the radio.
    private let horn = AVAudioPlayerNode()
    private var hornSounds: [String: AVAudioPCMBuffer] = [:], blasts = 0
    private lazy var hissSound = Self.buffer(RadioSound.openStatic(), format)
    private let format = AVAudioFormat(standardFormatWithSampleRate: RadioSound.sampleRate, channels: 1)!
    private var queue: [Message] = [], playing: Message?, turn = 0, attempt = 0
    /// The words of the call being heard, and when each is said.
    private var script: [(text: String, start: Double)] = [], began: Date?
    /// The whole sound of the call being heard, and how far into it the radio was paused.
    private var whole: AVAudioPCMBuffer?, stoppedAt: Double?
    /// Another app is in front, or the phone has taken the speaker, for a call or an alarm.
    private var isAway = false, isInterrupted = false
    var isPaused: Bool { isAway || isInterrupted }
    /// The player has paused the case, so every sound in it stops where it is and goes on from there (Heather: "Clicking pause should pause game
    /// including text and audio"). The instructor may still talk, and so may an entry of the log the player taps to hear again.
    var isHeld = false { didSet { if isHeld != oldValue { isHeld ? holdStill() : goOn() } } }
    private var again: Int?, hornWaits = false
    private func mayPlay(_ m: Message) -> Bool { !isHeld || m.id < 0 || m.id == again }
    private func holdStill() {
        if isReady, horn.isPlaying { horn.pause(); hornWaits = true }
        if let now = playing, !mayPlay(now) { freeze(); isSpeaking = false }
        tune(); if playing.map({ !mayPlay($0) }) ?? true { giveBack() }
    }
    private func goOn() {
        if hornWaits { hornWaits = false; if isReady, engine.isRunning, !isPaused { horn.play() } }
        if began == nil { thaw() }
        tune()
    }
    /// Seconds of this call heard so far. Nil until its sound starts.
    var heard: Double? { stoppedAt ?? began.map { Date().timeIntervalSince($0) } }
    /// How many words of this call have been said, for the log to follow. Zero until its sound starts.
    var wordsSaid: Int {
        guard let heard else { return 0 }
        let t = heard - AVAudioSession.sharedInstance().outputLatency
        return script.prefix { $0.start <= t + 0.08 }.count
    }
    var waiting: [Int] { queue.map(\.id) }
    var volume = 0.8 { didSet { if isReady { engine.mainMixerNode.outputVolume = Float(volume * volume) } } }
    var squelch = 0.25 { didSet { if squelch != oldValue { tune(); refit() } } }
    /// Whether anyone is at the radio, so that an open squelch may hiss.
    var isListening = false { didSet { if isListening != oldValue { tune() } } }
    /// Called when a call starts (with its message) and when the radio goes quiet (nil).
    var onChange: (Message?) -> Void = { _ in }
    private(set) var isReady = false

    private let load: @Sendable (String) -> [Float]?
    private let speaker: Speaker
    /// Seconds between looks at whether the speaker is free again.
    private let patience: Double

    init(speaker: Speaker = .phone, patience: Double = 2, load: @escaping @Sendable (String) -> [Float]? = { RadioVoice.recording($0) }) {
        self.load = load; self.speaker = speaker; self.patience = patience
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            let type = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, reason = n.userInfo?[AVAudioSessionInterruptionReasonKey] as? UInt
            MainActor.assumeIsolated { self?.interrupted(began: type == AVAudioSession.InterruptionType.began.rawValue, asleep: reason == 1) }
        }
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.speakerChanged() } }
    }
    /// Headphones came or went, which stops the engine. Say the interrupted call again.
    private func speakerChanged() {
        guard isReady, !isPaused, !engine.isRunning else { return }
        isHissing = false; hiss.stop()
        guard let now = playing else { tune(); return }
        let rest = [now] + queue; stop(); say(rest)
    }

    /// Reason 1 is old news: the app was asleep, which `pause` has already dealt with.
    private func interrupted(began: Bool, asleep: Bool) {
        guard !(began && asleep) else { return }
        if began { freeze(); isInterrupted = true; isAlone = false; askAgain() } else if isInterrupted { isInterrupted = false; thaw() }
        tune()
    }
    private var asking = 0
    /// The phone does not always say that an interruption is over: Siri, an alarm or another app's video can end without a word, and in
    /// build 12 the radio then stayed silent until the player left the game and came back (Heather: "sounds pauses but not always
    /// resumes"). So it asks for the speaker again every two seconds. During a telephone call the phone says no, and nothing happens.
    private func askAgain() {
        asking += 1; let mine = asking
        Task { @MainActor [weak self, patience] in
            while true {
                try? await Task.sleep(for: .seconds(patience))
                guard let self, self.asking == mine, self.isInterrupted else { return }
                guard !self.isAway, (try? self.speaker.open(false)) != nil else { continue }
                self.isInterrupted = false; self.thaw(); self.tune(); return
            }
        }
    }
    /// Holds the call where it is while another app is in front.
    func pause() { freeze(); isAway = true; tune(); giveBack() }
    /// Goes on from the same place. The phone does not always say that an interruption is over, so coming back ends it.
    func resume() { guard isPaused else { return }; isAway = false; isInterrupted = false; thaw(); tune() }
    private func freeze() {
        guard !isPaused, playing != nil, stoppedAt == nil else { return }
        stoppedAt = heard; began = nil; turn += 1; if isReady { player.stop() }
    }

    // MARK: Static between calls

    /// A call is coming out of the speaker, which quiets the static.
    private var isSpeaking = false { didSet { if isSpeaking != oldValue { tune() } } }
    private var isHissing = false, sample = 0
    /// Starts or stops the static to match the squelch knob.
    private func tune() {
        if isPaused || isSpeaking, isReady { horn.stop() }
        let wants = !isPaused && !isSpeaking && (sample > 0 || !isHeld && isListening && Squelch.isOpen(squelch))
        if wants, !isHissing || !hiss.isPlaying, let b = hissSound, start() {
            hiss.stop(); hiss.volume = 0.6; hiss.scheduleBuffer(b, at: nil, options: .loops); hiss.play(); isHissing = true
        } else if !wants, isHissing { hiss.stop(); isHissing = false }
    }
    /// Half a second of static to set the loudness by, when nothing else is being heard.
    func soundLevel() {
        guard !isPaused, !isSpeaking else { return }
        sample += 1; let mine = sample; tune()
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard let self, self.sample == mine else { return }
            self.sample = 0; self.tune()
        }
    }
    /// Works out the call being heard again for a new squelch setting, and goes on from the same place.
    private func refit() {
        guard let m = playing, whole != nil, let clips, Self.isReceived(m) else { return }
        fit += 1; let mine = fit, level = squelch
        Task.detached(priority: .userInitiated) {
            try? await Task.sleep(for: .milliseconds(80))        // a turning knob asks many times a second
            guard await MainActor.run(body: { [weak self] in self?.fit == mine }) else { return }
            let samples = Self.alarm(for: m) + Self.sound(for: m, clips: clips, squelch: level)
            await MainActor.run { [weak self] in
                guard let self, self.fit == mine, self.playing?.id == m.id, self.whole != nil, let b = Self.buffer(samples, self.format) else { return }
                self.whole = b
                guard self.stoppedAt == nil, self.isSpeaking, let t = self.heard else { return }       // paused, or already said
                self.turn += 1; self.sound(from: t, self.turn)
            }
        }
    }
    /// The recordings of this call before static was added, and how many times its sound was asked for again.
    private var clips: [[[Float]]]?, fit = 0
    /// Only a voice that comes in over the air goes through the squelch.
    nonisolated static func isReceived(_ m: Message) -> Bool { !m.speaker.isPhone && m.speaker != .station && m.speaker != .instructor }

    private func thaw() {
        guard !isPaused else { return }
        if let now = playing, !mayPlay(now) { return }        // the player has paused the case as well
        guard let now = playing else { if !queue.isEmpty { next() }; return }
        guard let t = stoppedAt, whole != nil else { queue.insert(now, at: 0); playing = nil; next(); return }      // its sound had not begun
        turn += 1; sound(from: max(0, t - 0.4), turn)       // back a little, so no word is lost
    }

    /// False in a public build, which has no recordings. The game then plays in text.
    nonisolated static var hasRecordings: Bool { !sheets.isEmpty || Bundle.main.url(forResource: Script.recordings.first?.name, withExtension: "m4a") != nil }

    // MARK: Music and podcasts from other apps

    /// The player's music or podcast has been paused so that a voice can be heard.
    private(set) var isAlone = false
    private var givenBack = Date.distantPast
    /// Pauses other audio, if there is any. The static between calls never does.
    private func quietOthers() {
        // Music that was just handed back may not have started yet.
        guard !isAlone, speaker.othersPlay() || Date().timeIntervalSince(givenBack) < 4 else { return }
        rest(); isAlone = true
    }
    /// Lets the other audio go on by itself.
    private func giveBack() {
        guard isAlone else { return }
        rest(); isAlone = false; givenBack = Date(); letGo(5)
    }
    /// The other app only goes on once the speaker has really been let go, so this tries again while the phone says it is still in use.
    private func letGo(_ tries: Int) {
        if speaker.close(true) || tries == 0 { tune(); return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard let self, !self.isAlone, !self.isSpeaking else { return }; self.rest(); self.letGo(tries - 1)
        }
    }
    /// Calls often come in twos and threes, so wait a moment before the music comes back.
    private func giveBackSoon() {
        guard isAlone else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard let self, self.playing == nil else { return }; self.giveBack()
        }
    }
    /// The engine has to be still while the phone's speaker changes hands.
    private func rest() { isHissing = false; if isReady { hiss.stop(); horn.stop(); player.stop(); engine.stop() } }
    /// One blast. A call always comes first, and other apps' music plays on.
    func blast(_ length: Double, loudness: Double) {
        let takes = Self.hornTakes(length); guard !takes.isEmpty else { return }
        let name = takes[blasts % takes.count]
        guard !isPaused, !isHeld, !isSpeaking, playing == nil, let b = hornSounds[name] ?? Self.hornSound(name).flatMap({ Self.buffer($0, format) }), start() else { return }
        blasts += 1; hornSounds[name] = b; horn.volume = Float(loudness * 0.5); horn.scheduleBuffer(b, at: nil); horn.play()
    }

    private func start(voice: Bool = false) -> Bool {
        if voice { quietOthers() }
        if isReady, engine.isRunning { return true }
        do {
            // Playback, so the radio is heard with the ring switch off. The VOL knob turns it down.
            // This comes before the engine is made, because changing it afterward can stop an engine that has just started.
            try speaker.open(isAlone)
            try engine.start(); engine.mainMixerNode.outputVolume = Float(volume * volume); isReady = true
        } catch { print("Radio audio is unavailable: \(error)"); return false }
        return true
    }

    /// `again` is an entry the player has asked to hear, which plays even while the case is paused.
    func say(_ messages: [Message], again: Int? = nil) {
        if let again { self.again = again }
        queue += messages.filter { !$0.speaker.isSilent }
        if queue.count > 8 { queue.removeFirst(queue.count - 8) }     // when time runs fast, only the latest calls matter
        if playing == nil, !isPaused { next() }
    }
    /// Calls nobody has heard to the end, starting with the one being heard.
    var unheard: [Message] { (playing.map { [$0] } ?? []) + queue }
    /// Cuts this call short and goes on to the next.
    func skip() { guard playing != nil, !isPaused else { return }; if isReady { player.stop() }; next() }
    func stop() { turn += 1; queue = []; playing = nil; began = nil; script = []; whole = nil; clips = nil; stoppedAt = nil; if isReady { player.stop() }; isSpeaking = false; onChange(nil); giveBackSoon() }

    private func next() {
        began = nil; script = []; whole = nil; clips = nil; stoppedAt = nil; isSpeaking = false
        guard let first = queue.firstIndex(where: mayPlay) else { turn += 1; playing = nil; onChange(nil); giveBackSoon(); return }       // the last call's clock is off too
        let m = queue.remove(at: first)
        if m.id != again { again = nil }
        playing = m; turn += 1; let mine = turn
        let level = squelch, load = load
        onChange(m)
        Task.detached(priority: .userInitiated) {
            let clips = Self.clips(for: m, load: load)
            // A call with no recording yet holds the radio for as long as it would take to say, and its words come up in silence.
            let isSilent = clips == nil && Script.recordings.first.flatMap { load($0.name) } != nil
            let alarm = clips == nil && !isSilent ? [] : Self.alarm(for: m), wait = Double(alarm.count) / RadioSound.sampleRate
            let samples = clips.map { alarm + Self.sound(for: m, clips: $0, squelch: level) } ?? (isSilent ? alarm + [Float](repeating: 0, count: m.silentLength) : nil)
            let words = m.words(clips: clips?.map { $0.map(\.count) } ?? (isSilent ? m.silentClips : []), times: clips == nil ? [:] : Self.times).map { (text: $0.text, start: $0.start + wait) }
            await MainActor.run { [weak self] in
                guard let self, self.turn == mine else { return }
                guard let samples, let b = Self.buffer(samples, self.format) else { self.playing = nil; self.next(); return }
                guard self.start(voice: true) else { self.tryAgain(m); return }
                self.failures = 0
                self.script = words; self.whole = b; self.clips = clips; self.sound(from: 0, mine)
                if self.squelch != level { self.refit() }
            }
        }
    }
    private var failures = 0
    /// The speaker could not be had just now, which builds 10 to 12 answered by dropping the call. Keep it and try again, a few times.
    private func tryAgain(_ m: Message) {
        failures += 1
        guard failures <= 5 else { failures = 0; playing = nil; next(); return }
        turn += 1; let mine = turn
        Task { @MainActor [weak self, patience] in
            try? await Task.sleep(for: .seconds(patience / 2))
            guard let self, self.turn == mine, self.playing?.id == m.id, !self.isPaused, self.mayPlay(m) else { return }
            self.queue.insert(m, at: 0); self.next()
        }
    }
    private func sound(from t: Double, _ mine: Int) {
        guard let whole, let b = t > 0 ? Self.rest(of: whole, from: t) : whole else { playing = nil; next(); return }
        guard start(voice: true) else { if let m = playing { tryAgain(m) }; return }
        stoppedAt = nil; play(b, from: t, mine); watch(b, from: t, mine)
    }
    nonisolated static func rest(of b: AVAudioPCMBuffer, from t: Double) -> AVAudioPCMBuffer? {
        let skip = Int(t * b.format.sampleRate), n = Int(b.frameLength) - skip
        return n > 0 ? buffer(Array(UnsafeBufferPointer(start: b.floatChannelData![0] + skip, count: n)), b.format) : nil
    }
    private func play(_ b: AVAudioPCMBuffer, from t: Double, _ mine: Int) {
        player.stop()       // one left over from a stopped engine would stay silent
        attempt += 1; let this = attempt
        player.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.turn == mine, self.attempt == this else { return }
                self.isSpeaking = false
                try? await Task.sleep(for: .milliseconds(250))
                guard self.turn == mine, self.attempt == this else { return }; self.next()
            }
        }
        isSpeaking = true; player.play(); began = Date().addingTimeInterval(-t)
    }
    /// The phone does not always say that a call has ended, or that its sound never began. One lost report must not hold up
    /// every call after it, as it could in builds 2 to 4. So check that the sound is moving, and move on by the clock.
    private func watch(_ b: AVAudioPCMBuffer, from t: Double, _ mine: Int) {
        let length = Double(b.frameLength) / RadioSound.sampleRate
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard let self, self.turn == mine else { return }
            if !self.isSounding, self.isSpeaking { self.isHissing = false; self.engine.stop(); if self.start(voice: true) { self.play(b, from: t, mine) } }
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
    /// The recordings of a blast this many seconds long. A real horn never sounds quite the same twice, so the common length has two, which
    /// take turns. They are cut from one real recording by `tools/sound/foghorn.py`.
    nonisolated static func hornTakes(_ length: Double) -> [String] { length == 1 ? ["fog-horn-1"] : length == 2 ? ["fog-horn-2a", "fog-horn-2b"] : length == 3 ? ["fog-horn-3"] : [] }
    nonisolated static func hornSound(_ name: String) -> [Float]? { Bundle.main.url(forResource: name, withExtension: "m4a").flatMap { samples($0) } }
    /// The alarm that sounds in the building as a crew is sent out: the station's own before the order to launch, and the air station's
    /// as Sector says the aircraft is launching. The sounds are made by `tools/sound/alarms.py`. Hearing the second one over the
    /// telephone line is for the game: nobody at the station would.
    nonisolated static func alarm(for m: Message) -> [Float] { alarm(m.speaker, m.line) }
    nonisolated static func alarm(_ speaker: StationCore.Speaker, _ line: String) -> [Float] {
        let isBoat = speaker == .station && line.split(separator: "@").first == "launch", isAir = speaker == .sector && Script.launchesAircraft.contains(line)
        guard isBoat || isAir, let s = Bundle.main.url(forResource: isBoat ? "alarm-boat" : "alarm-air", withExtension: "m4a").flatMap({ samples($0) }) else { return [] }
        let level: Float = isBoat ? 0.4 : 1        // the boat's is the louder recording. By ear against a voice, so a GUESS.
        return s.map { $0 * level } + [Float](repeating: 0, count: Int(0.3 * RadioSound.sampleRate))
    }
    /// Where a recording lies in its speaker's sheet, in samples. Recordings are packed one sheet per speaker, so the app stays small.
    struct Spot: Decodable {
        let sheet: String, start: Int, count: Int
        init(from d: Decoder) throws { var c = try d.unkeyedContainer(); sheet = try c.decode(String.self); start = try c.decode(Int.self); count = try c.decode(Int.self) }
    }
    nonisolated static let sheets: [String: Spot] = Bundle.main.url(forResource: "sheets", withExtension: "json").flatMap { try? JSONDecoder().decode([String: Spot].self, from: Data(contentsOf: $0)) } ?? [:]
    /// When each word of a recording is said, in seconds from its start. Empty in a public build, or if the file is missing.
    nonisolated static let times: [String: [Double]] = Bundle.main.url(forResource: "times", withExtension: "json").flatMap { try? JSONDecoder().decode([String: [Double]].self, from: Data(contentsOf: $0)) } ?? [:]
    nonisolated static func recording(_ name: String) -> [Float]? {
        if let s = sheets[name] { return Bundle.main.url(forResource: s.sheet, withExtension: "m4a").flatMap { samples($0, from: s.start, count: s.count) } }
        return Bundle.main.url(forResource: name, withExtension: "m4a").flatMap { samples($0) }
    }
    nonisolated static func samples(_ url: URL, from start: Int = 0, count: Int? = nil) -> [Float]? {
        guard let f = try? AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false), f.length > start else { return nil }
        let n = AVAudioFrameCount(min(count ?? .max, Int(f.length) - start)); f.framePosition = AVAudioFramePosition(start)
        guard let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: n), (try? f.read(into: b, frameCount: n)) != nil else { return nil }
        return Array(UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength)))
    }
}
