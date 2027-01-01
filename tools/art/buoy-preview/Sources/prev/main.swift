// Draws one buoy of each kind, by day and at night, as an SVG: swift run prev > buoys.svg
import Foundation
import StationCore
func hex(_ c: BuoyArt.RGB) -> String { String(format: "rgb(%d,%d,%d)", Int(c.r * 255), Int(c.g * 255), Int(c.b * 255)) }
nonisolated(unsafe) var n = 0, out = ""
func art(_ s: Buoy.Seen, _ tag: String?, _ night: Bool, _ x: Double, _ y: Double, _ k: Double, _ lean: Double) {
    let a = BuoyArt(s, night: night); out += "<g transform='translate(\(x) \(y)) scale(\(k))'><clipPath id='w\(n)'><path d='M-20 -30H20V0H\(a.beam + 0.6)C\(a.beam + 0.6) \(a.beam * 1.02) \(-a.beam - 0.6) \(a.beam * 1.02) \(-a.beam - 0.6) 0H-20Z'/></clipPath><g clip-path='url(#w\(n))'><g transform='rotate(\(lean))'>"
    for p in a.parts {
        n += 1; let d = "M" + p.points.map { "\($0.x) \($0.y)" }.joined(separator: "L") + (p.width > 0 ? "" : "Z"), one = p.colors.count == 1
        if !one { out += "<linearGradient id='g\(n)' gradientUnits='userSpaceOnUse' x1='\(p.from)' x2='\(p.to)' y1='0' y2='0'>" + p.colors.enumerated().map { "<stop offset='\(Double($0.offset) / Double(p.colors.count - 1))' stop-color='\(hex($0.element))'/>" }.joined() + "</linearGradient>" }
        let ink = one ? hex(p.colors[0]) : "url(#g\(n))"; out += p.width > 0 ? "<path d='\(d)' fill='none' stroke='\(ink)' stroke-width='\(p.width)' stroke-linecap='round' stroke-linejoin='round'/>" : "<path d='\(d)' fill='\(ink)' stroke='\(ink)' stroke-width='.08'/>"
    }
    if let tag, a.plateWidth > 0 { let size = min(3.6, a.plateWidth / (Double(tag.count) * 0.5)); out += "<text x='\(a.plate.x)' y='\(a.plate.y + size * 0.36)' font-size='\(size)' text-anchor='middle' font-family='V' fill='\(hex(night ? .init(a.number) : a.number))'>\(tag)</text>" }
    out += "</g></g></g>"; n += 1
}
extension BuoyArt.RGB { init(_ c: BuoyArt.RGB) { self = c } }
var kinds: [(Buoy.Seen, String?)] = [], have: Set<String> = []
for c in [Coast.ID.ludington, .marquette, .littlecreek] { for b in Buoy.all(c) { let s = b.seen(month: 7, day: 20)!; let k = s.looks.rawValue + (s.sound == .bell ? "b" : ""); if b.tag != nil || [.data, .mooring, .yellowNun, .litNotice].contains(s.looks), have.insert(k).inserted { kinds.append((s, b.tag)) } } }
let W = Double(kinds.count) * 92 + 20
for (r, night) in [false, true].enumerated() {
    let y = Double(r) * 210; out += "<rect x='0' y='\(y)' width='\(W)' height='210' fill='\(night ? "#3a4250" : "#dfe0c4")'/>"
    for (i, k) in kinds.enumerated() { art(k.0, k.1, night, 60 + Double(i) * 92, y + 110, 7, i % 3 == 1 ? 12 : 0); art(k.0, k.1, night, 60 + Double(i) * 92, y + 190, 1, 0) }
}
print("<svg xmlns='http://www.w3.org/2000/svg' width='\(W)' height='420'>" + out + "</svg>")
