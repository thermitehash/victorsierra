import Foundation

/// One square of the printed chart: how near it is for, and its place in the rows and columns of that level.
public struct ChartSquare: Hashable, Sendable {
    public let level: Int, column: Int, row: Int
    public init(level: Int, column: Int, row: Int) { self.level = level; self.column = column; self.row = row }
    /// Chart points across. Every square is 1,152 pixels, and 2 more all round so that no seam shows.
    public static let across = [0: 1536.0, 1: 768.0, 2: 384.0, 3: 192.0]
    public static let pixels = 1156
}

/// The part of a coast's chart that is kept as data, not as pictures: open water with its depth lines, and the country behind the shore.
/// Only the squares with a shoreline are pictures in the app. `tools/chart/pack_sea.py` makes the files, and the app's `ChartInk` draws from them.
public struct DrawnChart: Sendable {
    /// `<coast>-sheet.json`. It is small, and says which squares are drawn.
    public struct Sheet: Decodable, Sendable {
        /// Where the whole chart lies, in chart points: 48.5 to a nautical mile, from the north-west corner of the rules' chart.
        public let x: Double, y: Double, width: Double, height: Double
        /// Changes with anything the pictures are drawn from.
        public let version: String
        /// The squares to draw, and whether each is land.
        public let drawn: [ChartSquare: Bool]
        /// Where each 192-point square of the hills lies in the hills picture, counted from its first one, and how many stand in a row there.
        public let hills: [[Int]: Int], hillsAcross: Int

        private enum Key: String, CodingKey { case x, y, width, height, version, drawn, hills, hillsAcross }
        public init(from d: Decoder) throws {
            let c = try d.container(keyedBy: Key.self)
            x = try c.decode(Double.self, forKey: .x); y = try c.decode(Double.self, forKey: .y); width = try c.decode(Double.self, forKey: .width); height = try c.decode(Double.self, forKey: .height)
            version = try c.decode(String.self, forKey: .version); hillsAcross = try c.decode(Int.self, forKey: .hillsAcross)
            let rows = try c.decode([[Int]].self, forKey: .drawn)
            guard rows.allSatisfy({ $0.count == 4 }) else { throw DecodingError.dataCorruptedError(forKey: .drawn, in: c, debugDescription: "Four numbers for each square") }
            drawn = Dictionary(rows.map { (ChartSquare(level: $0[0], column: $0[1], row: $0[2]), $0[3] == 1) }, uniquingKeysWith: { a, _ in a })
            hills = Dictionary(try c.decode([[Int]].self, forKey: .hills).enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        }
        /// The corner of a square and its side, without the pixels that lap over. The closest level counts from the rules' chart, the others from the sheet.
        public func place(_ s: ChartSquare) -> (x: Double, y: Double, side: Double) {
            let a = ChartSquare.across[s.level]!
            return (Double(s.column) * a + (s.level == 3 ? 0 : x), Double(s.row) * a + (s.level == 3 ? 0 : y), a)
        }
        /// The squares in the order to draw them: around this place first, and what is seen from farther off before what is seen close in.
        public func order(fromX px: Double, y py: Double) -> [ChartSquare] {
            drawn.keys.map { s in let p = place(s); return (s, hypot(p.x + p.side / 2 - px, p.y + p.side / 2 - py) * (s.level == 3 ? 2 : 1)) }
                .sorted { ($0.1, $0.0.level, $0.0.column, $0.0.row) < ($1.1, $1.0.level, $1.0.column, $1.0.row) }.map(\.0)
        }
    }
    public enum Kind: Int, Sendable { case depth, middle, deep, lake, bridge, grid, fold }
    public struct Curve: Sendable { public let kind: Kind, points: [Vec] }

    /// `<coast>-sea.bin`: "VSS1", the number of curves, then for each its kind, whether its steps are long, its number of points, the first point, and a
    /// step to every next one, all little endian and in 1/64 of a chart point. Nil when the file is cut short or isn't one.
    public static func curves(_ data: Data) -> [Curve]? {
        data.withUnsafeBytes { b -> [Curve]? in
            var at = 8
            func has(_ n: Int) -> Bool { at + n <= b.count }
            func short(_ o: Int) -> Int { Int(Int16(littleEndian: b.loadUnaligned(fromByteOffset: o, as: Int16.self))) }
            func long(_ o: Int) -> Int { Int(Int32(littleEndian: b.loadUnaligned(fromByteOffset: o, as: Int32.self))) }
            guard has(0), b[0] == 0x56, b[1] == 0x53, b[2] == 0x53, b[3] == 0x31 else { return nil }
            var all: [Curve] = []; let count = long(4); guard count >= 0, count < 1_000_000 else { return nil }; all.reserveCapacity(count)
            for _ in 0..<count {
                guard has(16), let kind = Kind(rawValue: short(at)) else { return nil }
                let isLong = short(at + 2) == 1, n = long(at + 4); var x = long(at + 8), y = long(at + 12); at += 16
                guard n > 0, n < 10_000_000, has((n - 1) * (isLong ? 8 : 4)) else { return nil }
                var p = [Vec(Double(x) / 64, Double(y) / 64)]; p.reserveCapacity(n)
                for _ in 1..<max(n, 1) {
                    if isLong { x += long(at); y += long(at + 4); at += 8 } else { x += short(at); y += short(at + 2); at += 4 }
                    p.append(Vec(Double(x) / 64, Double(y) / 64))
                }
                all.append(Curve(kind: kind, points: p))
            }
            return at == b.count ? all : nil
        }
    }
}
