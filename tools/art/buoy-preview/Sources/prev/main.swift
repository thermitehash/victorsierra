// Draws one buoy of each kind, by day and at night, large and at the sizes of the game, as an SVG: swift run prev > buoys.svg
import Foundation
import StationCore
func hex(_ c: BuoyArt.RGB) -> String { String(format: "rgb(%d,%d,%d)", Int(c.r * 255), Int(c.g * 255), Int(c.b * 255)) }
nonisolated(unsafe) var n = 0, out = ""
func art(_ buoy: Buoy, _ s: Buoy.Seen, _ night: Bool, _ x: Double, _ y: Double, _ k: Double, _ lean: Double) {
    let a = BuoyArt(buoy, s, night: night), b = a.beam + 0.3, f = a.beam * BuoyArt.flat * 1.33
    out += "<g transform='translate(\(x) \(y)) scale(\(k))'><ellipse cx='1' cy='.6' rx='\(b + 0.5)' ry='\(b * 0.66)' fill='#05202a' opacity='.3'/><clipPath id='w\(n)'><path d='M-20 -30H20V0H\(b)C\(b) \(f) \(-b) \(f) \(-b) 0H-20Z'/></clipPath><g clip-path='url(#w\(n))'><g transform='rotate(\(lean))'>"
    for (i, p) in a.parts.enumerated() {
        if let p = a.plate, p.order == i { let tag = p.text, size = min(p.high * 1.35, p.width / (Double(tag.count) * 0.5)); out += "<g transform='matrix(\(p.along.x) \(p.along.y) \(-p.up.x) \(-p.up.y) \(p.at.x) \(p.at.y))'><text y='\(size * 0.36)' font-size='\(size)' text-anchor='middle' font-family='V' fill='\(hex(p.color))' opacity='.9'>\(tag)</text></g>" }
        n += 1; let d = "M" + p.points.map { String(format: "%.3f %.3f", $0.x, $0.y) }.joined(separator: "L") + (p.width > 0 ? "" : "Z"), one = p.colors.count == 1
        if !one { out += "<linearGradient id='g\(n)' gradientUnits='userSpaceOnUse' x1='\(p.from.x)' y1='\(p.from.y)' x2='\(p.to.x)' y2='\(p.to.y)'>" + p.colors.enumerated().map { "<stop offset='\(Double($0.offset) / Double(p.colors.count - 1))' stop-color='\(hex($0.element))'/>" }.joined() + "</linearGradient>" }
        let ink = one ? hex(p.colors[0]) : "url(#g\(n))"; out += p.width > 0 ? "<path d='\(d)' fill='none' stroke='\(ink)' stroke-width='\(p.width)' stroke-linejoin='round' opacity='\(p.alpha)'/>" : "<path d='\(d)' fill='\(ink)' opacity='\(p.alpha)'/>"
    }
    out += "</g></g></g>"; n += 1
}
var kinds: [(buoy: Buoy, seen: Buoy.Seen)] = [], have: Set<String> = []
for c in [Coast.ID.ludington, .marquette, .littlecreek] { for b in Buoy.all(c) { let s = b.seen(month: 7, day: 20)!; let k = s.looks.rawValue + (s.sound == .bell ? "b" : "") + (s.looks == .mooring && s.lamp != nil ? "l" : "") + ([.data, .mooring, .notice, .litNotice, .stripedPillar].contains(s.looks) && b.tag != nil ? "n" : ""); if b.tag != nil || [.data, .mooring, .yellowNun, .litNotice].contains(s.looks), have.insert(k).inserted { kinds.append((b, s)) } } }
let across = 6, W = Double(across) * 180, rows = (kinds.count + across - 1) / across
for (i, k) in kinds.enumerated() {
    let x = Double(i % across) * 180, lean = [0.0, 9, 0, -6, 4][i % 5]
    for (j, night) in [false, true].enumerated() {
        let y = Double(i / across * 2 + j) * 230; out += "<rect x='\(x)' y='\(y)' width='180' height='230' fill='\(night ? "#3a4250" : "#c9d2bd")'/>"
        art(k.buoy, k.seen, night, x + 75, y + 190, 12, lean); art(k.buoy, k.seen, night, x + 155, y + 190, 1, 0); art(k.buoy, k.seen, night, x + 152, y + 130, 1.8, 0)
    }
}
print("<svg xmlns='http://www.w3.org/2000/svg' width='\(W)' height='\(rows * 460)'>" + out + "</svg>")
