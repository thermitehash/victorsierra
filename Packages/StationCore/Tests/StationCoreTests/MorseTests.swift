import XCTest
@testable import StationCore

final class MorseTests: XCTestCase {
    private func dots(_ s: [Morse.Stroke], _ wpm: Double) -> [Int] { s.map { Int(($0.seconds / Morse.dot(wpm)).rounded()) * ($0.isDown ? 1 : -1) } }

    func testTimingFollowsTheStandard() {
        XCTAssertEqual(dots(Morse.send("AN E", wordsPerMinute: 20).strokes, 20), [1, -1, 3, -3, 3, -1, 1, -7, 1])
        // PARIS and the space after it are 50 dots, so twelve of them a minute is twelve words a minute.
        let paris = Morse.send("PARIS", wordsPerMinute: 12).strokes.reduce(0) { $0 + $1.seconds } + 7 * Morse.dot(12)
        XCTAssertEqual(paris, 5, accuracy: 0.0001)
    }
    func testSOSIsOneSignWithNoGaps() {
        XCTAssertEqual(dots(Morse.send("<SOS>", wordsPerMinute: 16).strokes, 16), [1, -1, 1, -1, 1, -1, 3, -1, 3, -1, 3, -1, 1, -1, 1, -1, 1])
    }
    func testNoTwoCharactersShareACode() { XCTAssertEqual(Set(Morse.code.values).count, Morse.code.count) }
    func testEveryCharacterReadsBack() {
        let all = String(Morse.code.keys.sorted())
        XCTAssertEqual(Morse.read(Morse.send(all).strokes, wordsPerMinute: 16), all)
    }
    func testAnUnevenHandCanStillBeRead() {
        let text = "WE ARE TAKING WATER AFT 44 20 N 86 45 W 23 PERSONS"
        for seed in 1...200 as ClosedRange<UInt64> {
            XCTAssertEqual(Morse.read(Morse.send(text, wordsPerMinute: 14, hand: 0.12, seed: seed).strokes, wordsPerMinute: 14), text)
        }
        XCTAssertEqual(Morse.send(text, hand: 0.1, seed: 3).strokes, Morse.send(text, hand: 0.1, seed: 3).strokes)
        XCTAssertNotEqual(Morse.send(text, hand: 0.1, seed: 3).strokes, Morse.send(text, hand: 0.1, seed: 4).strokes)
    }
    func testWordsMatchTheirPlaceInTheSound() {
        let sent = Morse.send("<SOS> DE WXYZ", hand: 0.1), total = sent.strokes.reduce(0) { $0 + $1.seconds }
        XCTAssertEqual(sent.words.map(\.text), ["SOS", "DE", "WXYZ"]); XCTAssertEqual(sent.words[0].start, 0)
        XCTAssertEqual(sent.words[2].end, total, accuracy: 0.0001)
        for (a, b) in zip(sent.words, sent.words.dropFirst()) { XCTAssertLessThan(a.end, b.start) }
    }
    func testWhatCannotBeSentIsNamed() {
        XCTAssertEqual(Morse.unsendable("Help! 50% gone"), ["!", "%"]); XCTAssertEqual(Morse.unsendable("<SOS> de wxyz, 2/3"), [])
        XCTAssertTrue(Morse.send("  ").strokes.isEmpty)
    }
    func testAlarmIsTwelveLongDashesInAMinute() {
        XCTAssertEqual(Morse.alarm.filter(\.isDown).map(\.seconds), [Double](repeating: 4, count: 12))
        XCTAssertEqual(Morse.alarm.reduce(0) { $0 + $1.seconds }, 59)
    }
    func testCalls() {
        XCTAssertEqual(Morse.distress(from: "WXYZ", message: "SINKING"), "<SOS> <SOS> <SOS> DE WXYZ WXYZ WXYZ SINKING")
        XCTAssertEqual(Morse.distress(from: "MZ", message: "SINKING", isEarly: true), "CQD CQD CQD DE MZ MZ MZ SINKING")
        XCTAssertEqual(Morse.received(from: "WXYZ", by: "WABC"), "<SOS> WXYZ WXYZ WXYZ DE WABC WABC WABC RRR <SOS>")
    }

    // MARK: Sound

    private func level(_ s: ArraySlice<Float>) -> Double { (s.reduce(0) { $0 + Double($1) * Double($1) } / Double(max(s.count, 1))).squareRoot() }
    private func pitch(_ s: ArraySlice<Float>, _ hz: Double) -> Double {
        var a = 0.0, b = 0.0
        for (i, v) in s.enumerated() { let p = 2 * .pi * hz * Double(i) / RadioSound.sampleRate; a += Double(v) * cos(p); b += Double(v) * sin(p) }
        return 2 * (a * a + b * b).squareRoot() / Double(s.count)
    }
    /// Listens to the finished sound and works out when the key was down, so a mistake in the sound can't hide behind right strokes.
    private func heard(_ s: [Float], _ wpm: Double) -> String {
        let step = 240, power = stride(from: 0, to: s.count - step, by: step).map { level(s[$0..<$0 + step]) }
        let line = (power.sorted()[power.count * 95 / 100]) * 0.45
        var strokes: [Morse.Stroke] = []
        for p in power { let d = p > line; if strokes.last?.isDown == d { strokes[strokes.count - 1].seconds += 0.01 } else { strokes.append(.init(d, 0.01)) } }
        if strokes.first?.isDown == false { strokes.removeFirst() }; if strokes.last?.isDown == false { strokes.removeLast() }
        return Morse.read(strokes, wordsPerMinute: wpm)
    }
    func testTheSoundItselfReadsBack() {
        let text = "SOS DE WXYZ SINKING 25 MILES"
        for sender in [OldRadio.Sender.tone(800), .spark(240), .spark(900)] {
            XCTAssertEqual(heard(OldRadio.render(Morse.send(text, wordsPerMinute: 14, hand: 0.08).strokes, from: sender, quality: 0.9, seed: 5), 14), text, "\(sender)")
        }
    }
    func testAToneHasItsPitch() {
        let s = OldRadio.render([.init(true, 2)], from: .tone(800), quality: 1, seed: 2)[20_000..<44_000]
        XCTAssertGreaterThan(pitch(s, 800), pitch(s, 500) * 20)
    }
    func testStaticGrowsAsTheSignalFails() {
        let quiet = [Morse.Stroke(false, 3)]
        let levels = [1, 0.7, 0.4, 0.1].map { level(OldRadio.render(quiet, from: .tone(800), quality: $0, seed: 2)[20_000..<60_000]) }
        XCTAssertEqual(levels, levels.sorted()); XCTAssertGreaterThan(levels[3], levels[0] * 5)
    }
    func testNothingClipsOrBreaks() {
        let voice = (0..<48_000).map { Float(0.6 * sin(Double($0) * 0.2)) }
        for q in stride(from: 0.0, through: 1, by: 0.25) {
            for s in [OldRadio.render(voice: [voice], quality: q, seed: 3), OldRadio.render(Morse.send("SOS").strokes, from: .spark(60), quality: q, seed: 3)] {
                XCTAssertTrue(s.allSatisfy { $0.isFinite && abs($0) <= 1 }); XCTAssertGreaterThan(s.count, 20_000)
            }
        }
        XCTAssertEqual(OldRadio.render(voice: [voice], quality: 0.5, seed: 3), OldRadio.render(voice: [voice], quality: 0.5, seed: 3))
    }
}
