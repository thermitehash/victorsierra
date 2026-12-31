import XCTest
@testable import StationCore

/// The words of a call come up when they are said. The times are stored with the recordings, which the public copy doesn't have.
final class WordTimeTests: XCTestCase {
    /// Every line of the game, with each word of its lists used once, and every step of every lesson.
    private func everyMessage() -> [Message] {
        let digits = ["43 58.2", "270", "007"], times = ["0905", "0030", "1300", "2145", "1010"]
        var out: [Message] = []
        func add(_ s: Speaker, _ line: String, _ p: [Piece]) { out.append(Message(id: out.count, time: 0, speaker: s, line: line, pieces: p, quality: 1, lost: [])) }
        for l in Script.all where !l.speaker.isSilent && Script.isHeard(l, on: .ludington) {
            let parts = Script.parts(l.template)
            let rounds = parts.map { p -> Int in switch p { case .list(_, let list): Script.lists[list]!.count; case .digits: digits.count; case .time: times.count; case .fixed: 1 } }.max() ?? 1
            for r in 0..<rounds {
                add(l.speaker, l.id, parts.map { p in
                    switch p {
                    case .fixed(let s): Piece(kind: .words, text: s)
                    case .list(_, let list): Piece(kind: .words, text: Script.lists[list]![r % Script.lists[list]!.count])
                    case .digits: Piece(kind: .digits, text: digits[r % digits.count])
                    case .time: Piece(kind: .time, text: times[r % times.count])
                    }
                })
            }
        }
        for s in Lesson.all.flatMap(\.steps) { add(.instructor, "lesson", [Piece(kind: .words, text: s)]) }
        return out
    }
    private func count(_ words: String) -> Int { words.hasPrefix("digit ") || words.hasPrefix("oh ") ? 1 : words.split(separator: " ").count }
    private func shown(_ m: Message) -> [String] { m.text.split(separator: " ").map(String.init) }

    /// Uneven times, as in real speech: the first word after 0.07 s, then a longer wait before each word.
    private static func say(_ n: Int) -> [Double] { (0..<n).map { i -> Double in let k = Double(i); return 0.07 + 0.2 * k + 0.01 * k * k } }
    private lazy var times: [String: [Double]] = {
        var t: [String: [Double]] = [:]
        for r in Script.recordings { t[r.name] = Self.say(count(r.words)) }
        return t
    }()
    private func clips(_ m: Message, _ times: [String: [Double]]) -> [[Int]] {
        m.pieces.map { p in Script.clips(m.speaker, p).map { name -> Int in let last: Double = times[name]?.last ?? 0.5; return Int((last + 0.3) * RadioSound.sampleRate) } }
    }

    func testEveryWordStartsWhenItsRecordingSaysIt() {
        let all = everyMessage(); XCTAssertGreaterThan(all.count, 400)
        for m in all {
            let c = clips(m, times), w = m.words(clips: c, times: times)
            XCTAssertEqual(w.map(\.text), shown(m), m.line)
            XCTAssertEqual(w.map(\.start), w.map(\.start).sorted(), m.text)
            // Where each recording begins in the sound, and so when each of its words must start.
            var at = RadioSound.lead(isInRoom: m.speaker == .instructor, isClean: m.speaker.isPhone || m.speaker == .station), due: [Double] = []
            for (p, lengths) in zip(m.pieces, c) { for (name, n) in zip(Script.clips(m.speaker, p), lengths) {
                due += times[name]!.map { at + $0 }; at += Double(n) / RadioSound.sampleRate + (m.speaker == .instructor ? 0 : RadioSound.gap)
            } }
            for x in w { XCTAssertTrue(due.contains { abs($0 - x.start) < 1e-6 }, "\(x) in \(m.text)") }
            // Where nothing is read out digit by digit, every word shown has a time of its own.
            if m.pieces.allSatisfy({ $0.kind == .words }), w.count == due.count { for (x, d) in zip(w, due) { XCTAssertEqual(x.start, d, accuracy: 1e-6, "\(x.text) in \(m.text)") } } else { XCTAssertLessThanOrEqual(w.count, due.count, m.text) }
        }
    }
    func testAJoinedCallWithNumbersFollowsItsRecordings() {
        let m = Message(id: 1, time: 0, speaker: .sector, line: "linkFix", pieces: [Piece(kind: .words, text: "At "), Piece(kind: .time, text: "0905"), Piece(kind: .words, text: ", the phone was at "), Piece(kind: .digits, text: "43 58.2"), Piece(kind: .words, text: " north.")], quality: 1, lost: [])
        let c = m.pieces.map { Script.clips(m.speaker, $0).map { _ in 24_000 } }, g = RadioSound.gap, names = m.pieces.map { Script.clips(m.speaker, $0) }
        var t: [String: [Double]] = [names[0][0]: [0.1], names[1][0]: [0.2], names[1][1]: [0.3], names[2][0]: [0.05, 0.3, 0.6, 0.8], names[4][0]: [0.15]]
        for (i, n) in names[3].enumerated() { t[n] = [0.01 * Double(i + 1)] }
        let w = m.words(clips: c, times: t), due = [0.1, 1.2 + g, 3.05 + 3 * g, 3.3 + 3 * g, 3.6 + 3 * g, 3.8 + 3 * g, 4.01 + 4 * g, 7.04 + 7 * g, 12.15 + 12 * g]        // "degrees" and "minutes" are said and not written
        XCTAssertEqual(w.map(\.text), ["At", "0905,", "the", "phone", "was", "at", "43", "58.2", "north."])
        for (x, d) in zip(w, due) { XCTAssertEqual(x.start, 0.22 + d, accuracy: 1e-6, x.text) }
    }
    /// With no times, or times that can't belong to the recording, the words spread out by their letters as before.
    func testARecordingWithNoGoodTimesSpreadsItsWords() {
        for m in everyMessage() {
            let c = clips(m, times), plain = m.words(clips: c).map(\.start)
            XCTAssertEqual(m.words(clips: c, times: ["other": [1]]).map(\.start), plain)
            for bad in [times.mapValues { $0 + [9] }, times.mapValues { $0.map { $0 + 60 } }, times.mapValues { _ in [] }, times.mapValues { $0.map { -$0 } }] { XCTAssertEqual(m.words(clips: c, times: bad).map(\.start), plain, m.text) }
            // Times for only some of its recordings are used where they exist, and the call still moves forward.
            let some = times.filter { $0.key.last! < "8" }, w = m.words(clips: c, times: some)
            XCTAssertEqual(w.map(\.text), shown(m)); XCTAssertEqual(w.map(\.start), w.map(\.start).sorted(), m.text)
        }
    }
    /// Checks the real file: WORD_TIMES=.../voices/sheets/times.json, beside sheets.json. Skipped in the public copy.
    func testTheStoredTimesFitEveryRecording() throws {
        guard let path = ProcessInfo.processInfo.environment["WORD_TIMES"] else { throw XCTSkip("This copy has no recordings") }
        let stored = try JSONDecoder().decode([String: [Double]].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let sheets = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path).deletingLastPathComponent().appendingPathComponent("sheets.json"))) as? [String: [Any]])
        for r in Script.recordings {
            guard let s = sheets[r.name], let n = s[2] as? Int else { continue }
            let t = try XCTUnwrap(stored[r.name], r.words)
            XCTAssertEqual(t.count, count(r.words), r.words); XCTAssertEqual(t, t.sorted(), r.words); XCTAssertGreaterThanOrEqual(t[0], 0); XCTAssertLessThan(t.last!, Double(n) / RadioSound.sampleRate, r.words)
        }
    }
}
