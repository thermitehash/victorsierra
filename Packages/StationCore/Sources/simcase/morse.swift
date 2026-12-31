import Foundation
import StationCore

/// simcase morse "TEXT" out.wav [spark|tone] [hertz] [words a minute] [quality] [squelch], or simcase am in.raw out.wav [quality] [squelch] for a voice.
/// The voice file is 24 kHz mono 32-bit floats.
func makeOldRadio(_ a: [String]) throws {
    func number(_ i: Int, _ d: Double) -> Double { a.count > i ? Double(a[i]) ?? d : d }
    let sound: [Float]
    if a[1] == "am" {
        let voice = try Data(contentsOf: URL(fileURLWithPath: a[2])).withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        sound = OldRadio.render(voice: [voice], quality: number(4, 0.8), squelch: number(5, 0), seed: 7)
    } else {
        let bad = Morse.unsendable(a[2]); guard bad.isEmpty else { print("No Morse code for:", bad); exit(1) }
        let sent = Morse.send(a[2], wordsPerMinute: number(6, 14), hand: 0.07, seed: 7), hz = number(5, 500)
        sound = OldRadio.render(sent.strokes, from: a.count > 4 && a[4] == "tone" ? .tone(hz) : .spark(hz), quality: number(7, 0.75), squelch: number(8, 0), seed: 7)
        for w in sent.words { print(String(format: "%6.2f  %@", w.start, w.text)) }
    }
    var d = Data()
    func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
    let n = UInt32(sound.count * 2), rate = UInt32(RadioSound.sampleRate)
    d += Data("RIFF".utf8); put(36 + n); d += Data("WAVEfmt ".utf8); put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(rate); put(rate * 2); put(UInt16(2)); put(UInt16(16)); d += Data("data".utf8); put(n)
    for s in sound { put(Int16(max(-1, min(1, s)) * 32_000)) }
    try d.write(to: URL(fileURLWithPath: a[3]))
}
