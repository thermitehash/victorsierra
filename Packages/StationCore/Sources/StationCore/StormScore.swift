/// Which part of the storm's music plays, and when. Only what the player has already heard or done may change it (rule 3).
/// Heather on the sample, December 30, 2026: "Love it". The moments, levels and bars are that sample's.
/// It only keeps time: the app plays the files, and tests can follow a whole case without any sound.
public struct StormScore: Sendable {
    public enum Section: String, CaseIterable, Sendable { case quiet, building, rising, peak, aftermath
        /// Seconds from one downbeat to the next time round.
        public var loop: Double { switch self { case .quiet, .building: 32; default: 16 } }
        /// How long its file sounds past the last bar. The end of the rising part is the start of the peak, so the two together would be far too loud.
        public var tail: Double { self == .rising ? 0 : StormScore.tail }
    }
    /// What should be heard now, and how loud against the file.
    public struct Cue: Equatable, Sendable { public let section: Section, level: Double; public init(_ s: Section, _ l: Double = 1) { section = s; level = l } }
    /// One playing of a file. Its first downbeat is at `start`, and it ends at `end` or fades from `fadesAt`.
    public struct Part: Equatable, Sendable {
        public let id: Int, section: Section, start: Double, level: Double
        public var end: Double { start + section.loop }
        public internal(set) var fadesAt: Double?, fade = tail
        func isOver(_ now: Double) -> Bool { now > min(end + StormScore.tail, (fadesAt ?? .infinity) + fade) }
        public func gain(_ now: Double) -> Double {
            guard let f = fadesAt, now >= f else { return level }
            return fade > 0 ? level * max(1 - (now - f) / fade, 0) : 0
        }
    }
    /// Each file has `lead` before its first downbeat, and a tail after its last bar that the next one plays over.
    public static let lead = 0.03, tail = 0.9, bar = 4.0
    /// After her last call one last bar dies away over three seconds, and then nothing is heard for eight.
    static let dying = 3.0, silence = 11.0
    /// Time enough to get a file ready.
    private static let notice = 0.3

    public private(set) var parts: [Part] = []
    private var count = 0, cutAt: Double?
    public init() {}

    static func heard(_ line: String, _ s: StormState) -> Bool { s.messages.contains { $0.line == line } }
    /// What fits the story so far. Nil once the case is closed: the review and the history page have no music.
    public static func cue(_ s: StormState) -> Cue? {
        if s.closed != nil { return nil }
        if !s.finds.isEmpty { return Cue(.aftermath) }
        if heard("cut", s) { return Cue(.building, 0.5) }
        if heard("mayday", s) { return Cue(.rising) }        // once, and then the peak goes round
        return Cue(s.crews.values.contains { $0.isOrdered } || s.given["watch"] != nil || s.given["panAll"] != nil ? .building : .quiet)
    }

    /// Called many times a second. Returns the parts that have to be made ready now.
    public mutating func follow(_ s: StormState, now: Double) -> [Part] {
        parts.removeAll { $0.isOver(now) }
        let before = count
        guard let cue = Self.cue(s) else { if let i = playing { end(i, at: now, over: Self.dying) }; return [] }
        if Self.heard("cut", s), s.finds.isEmpty {
            if cutAt == nil {
                // A case that is opened again later than that has had its silence.
                if s.messages.last(where: { $0.line == "cut" }).map({ s.clock - $0.time < 120 }) != true { cutAt = -.infinity }
                else if let i = playing { let at = change(i, now); add(Cue(.aftermath, 0.71), at: at); end(parts.count - 1, at: at, over: Self.dying); cutAt = at }
                else { cutAt = now }
            }
            if now < cutAt! + Self.silence { return made(before) }
        }
        if let i = playing {
            let p = parts[i]
            if p.section == cue.section || cue.section == .rising && p.section == .peak {
                if now > p.end - 1 { add(Cue(cue.section == .rising ? .peak : cue.section, cue.level), at: bar(after: now, from: p.end)) }
            } else { add(cue, at: change(i, now)) }
        } else if parts.isEmpty { add(cue, at: now + Self.notice) }
        return made(before)
    }
    /// Silence at once, when the player pauses. The story goes on from where it was.
    public mutating func stop() { parts = [] }

    private var playing: Int? { parts.indices.last { parts[$0].fadesAt == nil } }
    private func made(_ before: Int) -> [Part] { parts.filter { $0.id >= before } }
    private mutating func add(_ c: Cue, at t: Double) { parts.append(Part(id: count, section: c.section, start: t, level: c.level)); count += 1 }
    private mutating func end(_ i: Int, at t: Double, over f: Double) { parts[i].fadesAt = t; parts[i].fade = f }
    /// The first bar line there is still time for.
    private func bar(after now: Double, from t: Double) -> Double { t + max(((now + Self.notice - t) / Self.bar).rounded(.up), 0) * Self.bar }
    /// Ends a part at the next bar, or never lets it sound if it hasn't begun.
    private mutating func change(_ i: Int, _ now: Double) -> Double {
        let p = parts[i], t = bar(after: now, from: p.start); end(i, at: t, over: t == p.start ? 0 : Self.tail); return t
    }
}
