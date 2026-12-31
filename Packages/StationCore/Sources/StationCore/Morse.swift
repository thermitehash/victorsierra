import Foundation

/// International Morse code, made from any text. The code and its timing are from ITU-R M.1677: a dash is three dots long,
/// with one dot of quiet inside a letter, three between letters and seven between words.
public enum Morse {
    /// The key held down, or let up, for a while.
    public struct Stroke: Equatable, Sendable {
        public var isDown: Bool, seconds: Double
        public init(_ isDown: Bool, _ seconds: Double) { self.isDown = isDown; self.seconds = seconds }
    }
    /// One word and when it is sent, for a transcript that follows along.
    public struct Word: Equatable, Sendable { public var text: String, start: Double, end: Double }

    static let code: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "É": "..-..", "F": "..-.", "G": "--.", "H": "....", "I": "..", "J": ".---",
        "K": "-.-", "L": ".-..", "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.", "S": "...", "T": "-",
        "U": "..-", "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--", "Z": "--..",
        "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....", "6": "-....", "7": "--...", "8": "---..", "9": "----.", "0": "-----",
        ".": ".-.-.-", ",": "--..--", ":": "---...", "?": "..--..", "'": ".----.", "-": "-....-", "/": "-..-.", "(": "-.--.", ")": "-.--.-",
        "\"": ".-..-.", "=": "-...-", "+": ".-.-.", "@": ".--.-.",
    ]
    private static let letters: [String: Character] = Dictionary(uniqueKeysWithValues: code.map { ($1, $0) })

    /// Characters of a text that Morse has no code for. Empty means that all of it can be sent.
    public static func unsendable(_ text: String) -> [Character] {
        text.uppercased().filter { !$0.isWhitespace && $0 != "<" && $0 != ">" && code[$0] == nil }.map { $0 }
    }

    /// The dots and dashes of one word, a string for each letter. Letters inside < > are run together as one sign, as SOS is.
    static func signs(_ word: String) -> [String] {
        var signs: [String] = [], joined: String?
        for c in word.uppercased() {
            if c == "<" { joined = "" } else if c == ">" { if let j = joined, !j.isEmpty { signs.append(j) }; joined = nil }
            else if let s = code[c] { if joined != nil { joined! += s } else { signs.append(s) } }
        }
        if let j = joined, !j.isEmpty { signs.append(j) }
        return signs
    }

    /// Seconds in one dot. The word PARIS and the space after it make 50 dots, the usual way to count words a minute.
    public static func dot(_ wordsPerMinute: Double) -> Double { 60 / (50 * wordsPerMinute) }

    /// What the operator's key does to send this text. A `hand` above zero makes the timing uneven, as a person's is.
    /// The same seed always gives the same hand.
    public static func send(_ text: String, wordsPerMinute: Double = 16, hand: Double = 0, seed: UInt64 = 1) -> (strokes: [Stroke], words: [Word]) {
        var r = SeededRandom(seed: seed), out: [Stroke] = [], words: [Word] = [], t = 0.0
        let dot = dot(wordsPerMinute)
        func add(_ down: Bool, _ dots: Double) {
            // Held to a range that can still be told apart: a dot never becomes a dash, nor a word gap a letter gap.
            let s = dots * dot * (hand > 0 ? min(max(r.gaussian(1, hand), 0.75), 1.35) : 1)
            out.append(.init(down, s)); t += s
        }
        for word in text.split(whereSeparator: \.isWhitespace) {
            let signs = signs(String(word)); guard !signs.isEmpty else { continue }
            if !out.isEmpty { add(false, 7) }
            let start = t
            for (i, sign) in signs.enumerated() {
                if i > 0 { add(false, 3) }
                for (j, mark) in sign.enumerated() { if j > 0 { add(false, 1) }; add(true, mark == "." ? 1 : 3) }
            }
            words.append(.init(text: String(word).filter { $0 != "<" && $0 != ">" }, start: start, end: t))
        }
        return (out, words)
    }

    /// Reads a key's strokes back into text. Used to check that what is heard says what the transcript says.
    public static func read(_ strokes: [Stroke], wordsPerMinute: Double) -> String {
        let dot = dot(wordsPerMinute); var text = "", sign = ""
        func finish() { if !sign.isEmpty { text += sign == "...---..." ? "SOS" : letters[sign].map(String.init) ?? "#"; sign = "" } }
        for s in strokes {
            let n = s.seconds / dot
            if s.isDown { sign += n < 2 ? "." : "-" } else if n > 5 { finish(); text += " " } else if n > 2 { finish() }
        }
        finish(); return text
    }

    /// The alarm that rang bells on ships whose operator was off watch: twelve dashes of four seconds, one second apart, in one
    /// minute (47 CFR 80.317). Its first year is not confirmed, so leave it out of early events.
    public static let alarm: [Stroke] = (0..<12).flatMap { $0 == 0 ? [Stroke(true, 4)] : [Stroke(false, 1), Stroke(true, 4)] }
    /// Two long dashes for others to take a bearing on, 10 to 15 seconds each (47 CFR 80.319).
    public static let bearing: [Stroke] = [Stroke(true, 12), Stroke(false, 1), Stroke(true, 12)]

    // MARK: Calls

    /// A ship's call for help. Ships that sent Morse called CQD from 1904, and SOS under the rules in force from July 1908.
    /// Many operators went on sending CQD for some years.
    public static func distress(from callSign: String, message: String, isEarly: Bool = false) -> String {
        let signal = isEarly ? "CQD CQD CQD" : "<SOS> <SOS> <SOS>"
        return "\(signal) DE \(callSign) \(callSign) \(callSign) \(message)"
    }
    /// The answer that a distress message was received (47 CFR 80.322).
    public static func received(from ship: String, by us: String) -> String { "<SOS> \(ship) \(ship) \(ship) DE \(us) \(us) \(us) RRR <SOS>" }
}
