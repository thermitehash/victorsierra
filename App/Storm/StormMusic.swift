import AVFoundation
import StationCore

/// The storm's music. It follows the story, and only what the player has already heard or done may change it (rule 3).
/// Heather on the sample, December 30, 2026: "Love it". The files are in the private repository. Without them the event is silent.
@MainActor
final class StormMusic {
    enum Section: String, CaseIterable { case quiet, building, rising, peak, aftermath
        /// Seconds from one downbeat to the next time round. From sections.json, beside the files.
        var loop: Double { switch self { case .quiet, .building: 32; default: 16 } }
    }
    /// What should be heard now, and how loud against the file. Nil is silence.
    struct Cue: Equatable { let section: Section, level: Double }
    /// After her last call the music stops, and stays away for a while. In real seconds since it was heard.
    static let silence = 11.0
    static func cue(_ s: StormState, sinceCut: Double?) -> Cue? {
        func heard(_ l: String) -> Bool { s.messages.contains { $0.line == l } }
        if s.closed != nil { return nil }
        if !s.finds.isEmpty { return Cue(section: .aftermath, level: 1) }
        if heard("cut") { return (sinceCut ?? .infinity) < silence ? nil : Cue(section: .building, level: 0.5) }
        if heard("mayday") { return Cue(section: .rising, level: 1) }        // once, and then the peak goes round
        return Cue(section: s.crews.values.contains { $0.isOrdered } || s.given["watch"] != nil || s.given["panAll"] != nil ? .building : .quiet, level: 1)
    }

    static func file(_ s: Section) -> URL? { Bundle.main.url(forResource: "storm-\(s.rawValue)", withExtension: "m4a") ?? Bundle.main.url(forResource: "storm-\(s.rawValue)", withExtension: "m4a", subdirectory: "Voices") }
    static let isThere = Section.allCases.allSatisfy { file($0) != nil }

    /// Each file has this much before its first downbeat, and a tail after its last bar that the next one plays over.
    private static let lead = 0.03, tail = 0.9, bar = 4.0
    private struct Voice { let node: AVAudioPlayerNode, section: Section, start: Double; var end: Double, fadesAt: Double? }
    private lazy var engine = AVAudioEngine()
    private var nodes: [AVAudioPlayerNode] = [], turn = 0, sounds: [Section: AVAudioPCMBuffer] = [:], voices: [Voice] = [], level = 0.0, cutAt: Double?, isOpen = false

    /// Called many times a second. Seconds are those of the phone's own sound clock.
    func follow(_ s: StormState, plays: Bool, volume: Double) {
        guard Self.isThere else { return }
        guard plays, volume > 0 else { stop(); return }
        let now = CACurrentMediaTime()
        if s.messages.contains(where: { $0.line == "cut" }) { if cutAt == nil { cutAt = s.messages.last?.line == "cut" ? now : 0 } }
        guard let cue = Self.cue(s, sinceCut: cutAt.map { now - $0 }) else { fadeAll(at: now, over: 3); return }
        guard open() else { return }
        voices.removeAll { now > $0.end + Self.tail || $0.fadesAt.map { now > $0 + Self.tail } == true }
        level += (cue.level - level) * 0.05
        if let v = voices.last, v.fadesAt == nil {
            let isSame = v.section == cue.section || cue.section == .rising && v.section == .peak
            if isSame { if now > v.end - 1 { play(cue.section == .rising ? .peak : cue.section, at: v.end) } }
            else {
                // A change waits for the next bar.
                let next = v.start + ((now + 0.3 - v.start) / Self.bar).rounded(.up) * Self.bar
                voices[voices.count - 1].fadesAt = next; play(cue.section, at: next)
            }
        } else if voices.isEmpty { level = cue.level; play(cue.section, at: now + 0.3) }
        for v in voices { v.node.volume = Float(volume * 0.7 * level * (v.fadesAt.map { min(max(1 - (now - $0) / Self.tail, 0), 1) } ?? 1)) }
    }
    func stop() {
        guard isOpen else { return }
        nodes.forEach { $0.stop() }; voices = []; engine.stop(); isOpen = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    private func fadeAll(at now: Double, over s: Double) {
        guard isOpen else { return }
        for i in voices.indices where voices[i].fadesAt == nil { voices[i].fadesAt = now }
        for v in voices { v.node.volume *= Float(max(1 - 0.15 / s, 0)) }
        if voices.allSatisfy({ now > ($0.fadesAt ?? now) + s }) { stop() }
    }
    private func play(_ s: Section, at t: Double) {
        guard let b = sounds[s] else { return }
        let n = nodes[turn % nodes.count]; turn += 1; n.stop(); n.volume = 0
        n.scheduleBuffer(b, at: nil, options: []); n.play(at: AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: t - Self.lead)))
        voices.append(Voice(node: n, section: s, start: t, end: t + s.loop, fadesAt: nil))
    }
    /// It never takes the speaker from another app: while something else plays, the storm has no music.
    private func open() -> Bool {
        if isOpen { if engine.isRunning { return true }; isOpen = false; voices = [] }
        let session = AVAudioSession.sharedInstance(); guard !session.isOtherAudioPlaying else { return false }
        if sounds.isEmpty {
            for s in Section.allCases { guard let u = Self.file(s), let f = try? AVAudioFile(forReading: u), let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil else { return false }; sounds[s] = b }
            let format = sounds[.quiet]!.format
            nodes = (0..<3).map { _ in let n = AVAudioPlayerNode(); engine.attach(n); engine.connect(n, to: engine.mainMixerNode, format: format); return n }
        }
        do { try session.setCategory(.ambient, options: .mixWithOthers); try session.setActive(true); try engine.start(); isOpen = true; return true } catch { print("No storm music: \(error)"); return false }
    }
}
