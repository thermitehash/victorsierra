import SwiftUI
import StationCore

extension Plot {
    /// The car ferry Wolverine. Close in it is its own model seen from above, far bigger than the boats (`Fleet`). Farther out it is the
    /// plotter's symbol for another vessel, and it changes at the same zoom as they do.
    func ferry(_ c: inout GraphicsContext, _ s: CGSize, _ f: Ferry, _ symbols: Double) {
        let q = view.point(f.position, s)
        if symbols > 0 { c.drawLayer { l in l.opacity = symbols; l.otherVessel(at: q, heading: f.heading, vector: SeaLook.vector(f.speedKnots, view.zoom)) } }
        guard symbols < 1 else { return }
        // 410 feet by 59. Drawn larger than life like the other pieces, in the same proportion. Smaller near a dock, where it
        // would cover the station, and its true size once the chart is close enough for that.
        let port = (Place.ferryDocks.map { $0.distance(to: f.position) }.min() ?? 0) * view.scale
        vessel(&c, q, Fleet.Look(model: "ferry"), long: max(34 + 44 * min(port / 160, 1), 125 * view.scale), faces: f.heading, knots: f.speedKnots, opacity: 1 - symbols)
    }
}
