import XCTest
@testable import StationCore

final class RadioSoundTests: XCTestCase {
    private func tone(_ hz: Double, _ seconds: Double = 0.6) -> [Float] {
        (0..<Int(seconds * RadioSound.sampleRate)).map { Float(0.4 * sin(2 * .pi * hz * Double($0) / RadioSound.sampleRate)) }
    }
    private func call(_ pieces: [[[Float]]], quality: Double = 1, squelch: Double = 0.2, lost: Set<Int> = [], phone: Bool = false, ours: Bool = false) -> [Float] {
        RadioSound.render(.init(pieces: pieces, lost: lost, quality: quality, squelch: squelch, isPhone: phone, isOurs: ours, seed: 9))
    }
    private func level(_ s: ArraySlice<Float>) -> Double { (s.reduce(0) { $0 + Double($1) * Double($1) } / Double(max(s.count, 1))).squareRoot() }
    /// How much of one pitch is present.
    private func pitch(_ s: ArraySlice<Float>, _ hz: Double) -> Double {
        var a = 0.0, b = 0.0
        for (i, v) in s.enumerated() { let p = 2 * .pi * hz * Double(i) / RadioSound.sampleRate; a += Double(v) * cos(p); b += Double(v) * sin(p) }
        return 2 * (a * a + b * b).squareRoot() / Double(s.count)
    }

    func testTheSameCallAlwaysSoundsTheSame() {
        XCTAssertEqual(call([[tone(900)]], quality: 0.4), call([[tone(900)]], quality: 0.4))
    }
    func testNothingClipsOrBreaks() {
        for q in stride(from: 0.0, through: 1, by: 0.1) { for s in [0, 0.5, 1.0] {
            let x = call([[tone(700), tone(1500)]], quality: q, squelch: s)
            XCTAssertTrue(x.allSatisfy { $0.isFinite && abs($0) <= 1.25 }); XCTAssertGreaterThan(x.count, 20_000)
        } }
        XCTAssertFalse(call([]).isEmpty, "a call with no recordings still renders")
    }
    func testOnlyVoicePitchesGetThrough() {
        let mid = 8_000..<16_000
        let low = pitch(call([[tone(80)]], ours: true)[mid], 80), voice = pitch(call([[tone(1000)]], ours: true)[mid], 1000), high = pitch(call([[tone(7000)]], ours: true)[mid], 7000)
        XCTAssertGreaterThan(voice, 0.3); XCTAssertLessThan(low, voice * 0.12); XCTAssertLessThan(high, voice * 0.12)
    }
    func testWeakSignalsHaveMoreStaticAndLessVoice() {
        func parts(_ q: Double) -> (voice: Double, noise: Double) {
            let s = call([[tone(1000, 4)]], quality: q, squelch: 0)[12_000..<84_000]
            let v = pitch(s, 1000); return (v, (max(0, pow(level(s), 2) - v * v / 2)).squareRoot())
        }
        // An FM voice holds up while the static grows, then goes under all at once.
        let clear = parts(1), weak = parts(0.35), gone = parts(0)
        XCTAssertGreaterThan(weak.noise, clear.noise * 2); XCTAssertGreaterThan(weak.voice, clear.voice * 0.6); XCTAssertGreaterThan(clear.voice, gone.voice * 1.5)
    }
    func testAGoodSignalIsNearlyQuiet() {
        let hush = [Float](repeating: 0, count: 48_000)
        let quiet = level(call([[hush]], quality: 0.8)[12_000..<40_000]), voice = level(call([[tone(1000, 2)]], quality: 0.8)[12_000..<40_000])
        XCTAssertLessThan(quiet, voice * 0.07, "static stays well under the voice")
    }
    func testSwallowedWordsBecomeStatic() {
        let t = tone(1000, 1), n = t.count
        let heard = call([[t], [t]], quality: 0.6, squelch: 0), lost = call([[t], [t]], quality: 0.6, squelch: 0, lost: [1])
        let second = (n + 12_000)..<(2 * n)
        XCTAssertLessThan(pitch(lost[second], 1000), pitch(heard[second], 1000) * 0.4)
    }
    func testPhoneAndOwnVoiceHaveNoStatic() {
        let hush = [Float](repeating: 0, count: 24_000)
        XCTAssertLessThan(level(call([[hush]], quality: 0.2, phone: true)[4_000..<20_000]), 0.0001)
        XCTAssertLessThan(level(call([[hush]], quality: 0.2, ours: true)[4_000..<20_000]), 0.0001)
        XCTAssertGreaterThan(level(call([[hush]], quality: 0.2, squelch: 0)[4_000..<20_000]), 0.01)
    }
    func testSquelchQuietsAWeakSignal() {
        let hush = [Float](repeating: 0, count: 48_000)
        XCTAssertLessThan(level(call([[hush]], quality: 0.1, squelch: 1)[12_000..<40_000]), level(call([[hush]], quality: 0.1, squelch: 0)[12_000..<40_000]) * 0.7)
    }
    func testAnOpenSquelchLetsTheNoiseThrough() {
        let s = RadioSound.openStatic(), v = level(s[...])
        XCTAssertEqual(Double(s.count), 4 * RadioSound.sampleRate); XCTAssertTrue((0.03...0.35).contains(v), "\(v)")
        XCTAssertTrue(s.allSatisfy { $0.isFinite && abs($0) <= 0.98 })
        // Steady all the way round, with no jump where it starts again.
        for i in 0..<8 { XCTAssertEqual(level(s[(i * 12_000)..<((i + 1) * 12_000)]), v, accuracy: v * 0.25) }
        XCTAssertLessThan(abs(s[0] - s[s.count - 1]), Float(v * 3))
    }
    func testATightSquelchCutsOnlyWeakCalls() {
        let t = tone(1000, 3), mid = 12_000..<60_000
        func voice(_ q: Double, _ s: Double) -> Double { pitch(call([[t]], quality: q, squelch: s)[mid], 1000) }
        XCTAssertLessThan(voice(0.2, 0.9), voice(0.2, 0) * 0.1, "a weak call is cut off")
        XCTAssertGreaterThan(voice(0.95, 1), voice(0.95, 0) * 0.95, "a strong one still gets through")
        XCTAssertGreaterThan(voice(0.35, 0.25), voice(0.35, 0) * 0.9, "the usual setting loses very little")
        let shut = call([[t]], quality: 0.1, squelch: 1)
        XCTAssertLessThan(level(shut[24_000...]), 0.01, "no ending from a call that was never let through")
        XCTAssertEqual(shut.count, call([[t]], quality: 0.1, squelch: 0).count, "the same length, so the knob can turn in the middle of a call")
    }
    func testKnobSteps() {
        XCTAssertEqual(RadioKnob.step(0.25), 3); XCTAssertEqual(RadioKnob.moved(0.25, by: -1), 0.2); XCTAssertEqual(RadioKnob.moved(0.8, by: 1), 0.9)
        XCTAssertEqual(RadioKnob.moved(1, by: 1), 1); XCTAssertEqual(RadioKnob.moved(0, by: -1), 0)
        var v = 0.0; for _ in 0..<12 { v = RadioKnob.moved(v, by: 1) }; XCTAssertEqual(v, 1)
        XCTAssertEqual(RadioKnob.turned(0.5, right: 0, down: -65), 1); XCTAssertEqual(RadioKnob.turned(0.5, right: 0, down: 500), 0)
        XCTAssertTrue(Squelch.isOpen(0.1)); XCTAssertFalse(Squelch.isOpen(0.2)); XCTAssertFalse(Squelch.isOpen(0.25))
        for k in RadioKnob.allCases { for n in 0...10 { XCTAssertLessThan(k.note(Double(n) / 10).count, 62) } }
    }
}
