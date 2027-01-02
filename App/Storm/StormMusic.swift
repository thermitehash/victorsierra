import AVFoundation
import StationCore

/// Plays the storm's music. What plays when is in `StormScore`. The files are in the private repository. Without them the event is silent.
@MainActor
final class StormMusic {
    typealias Section = StormScore.Section
    static func file(_ s: Section) -> URL? { Bundle.main.url(forResource: "storm-\(s.rawValue)", withExtension: "m4a") ?? Bundle.main.url(forResource: "storm-\(s.rawValue)", withExtension: "m4a", subdirectory: "Voices") }
    static let isThere = Section.allCases.allSatisfy { file($0) != nil }

    private(set) lazy var engine = AVAudioEngine()
    private(set) var score = StormScore()
    private var nodes: [AVAudioPlayerNode] = [], sounds: [Section: AVAudioPCMBuffer], isOpen = false
    /// Tests bring sounds of their own.
    init(sounds: [Section: AVAudioPCMBuffer] = [:]) { self.sounds = sounds }

    private static func load(_ s: Section) -> AVAudioPCMBuffer? {
        guard let u = file(s), let f = try? AVAudioFile(forReading: u), let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil else { return nil }
        let rate = f.processingFormat.sampleRate, n = Int((StormScore.lead + s.loop) * rate), fade = Int(StormScore.lead * rate)
        if s.tail == 0, n < Int(b.frameLength), let d = b.floatChannelData {
            for c in 0..<Int(b.format.channelCount) { for i in 0..<fade { d[c][n - fade + i] *= (1 - Float(i) / Float(fade)).squareRoot() } }
            b.frameLength = AVAudioFrameCount(n)
        }
        return b
    }

    /// Called many times a second. Seconds are those of the phone's own sound clock.
    func follow(_ s: StormState, plays: Bool, volume: Double) {
        guard Self.isThere || !sounds.isEmpty else { return }
        guard plays, volume > 0, s.closed == nil || isOpen else { stop(); return }
        guard open() else { return }
        let new = score.follow(s, now: CACurrentMediaTime())
        for p in new {
            guard let b = sounds[p.section] else { continue }
            let n = node(p); n.stop(); n.volume = 0
            n.scheduleBuffer(b, at: nil, options: []); n.play(at: AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: p.start - StormScore.lead)))
        }
        // Three decibels under the files, so that one part's tail over the next can't distort.
        let now = CACurrentMediaTime(); for p in score.parts { node(p).volume = Float(volume * 0.7 * p.gain(now)) }
        if s.closed != nil, score.parts.isEmpty { stop() }
    }
    func stop() {
        score.stop(); guard isOpen else { return }
        nodes.forEach { $0.stop() }; engine.stop(); isOpen = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    private func node(_ p: StormScore.Part) -> AVAudioPlayerNode { nodes[p.id % nodes.count] }
    /// It never takes the speaker from another app: while something else plays, the storm has no music.
    /// Like the radio, it is heard when the phone is set to silent. SETTINGS has Music.
    private func open() -> Bool {
        if isOpen { if engine.isRunning { return true }; isOpen = false; score.stop() }
        let session = AVAudioSession.sharedInstance(); guard !session.isOtherAudioPlaying else { return false }
        if sounds.isEmpty { for s in Section.allCases { guard let b = Self.load(s) else { sounds = [:]; return false }; sounds[s] = b } }
        if nodes.isEmpty, let format = sounds[.quiet]?.format {
            nodes = (0..<4).map { _ in let n = AVAudioPlayerNode(); engine.attach(n); engine.connect(n, to: engine.mainMixerNode, format: format); return n }
        }
        do { try session.setCategory(.playback, options: .mixWithOthers); try session.setActive(true); try engine.start(); isOpen = true; return true } catch { print("No storm music: \(error)"); return false }
    }
}
