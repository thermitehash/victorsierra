import SwiftUI
import StationCore

/// What is known about the boat that was tapped, on the chart's left edge.
struct ShipCard: View {
    let card: BoatCard, tone: Tone, close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            picture.frame(maxWidth: .infinity).frame(height: 62).background(Color(red: 0.15, green: 0.22, blue: 0.26), in: RoundedRectangle(cornerRadius: 5)).accessibilityHidden(true)
            Text(card.name).font(.radio(18, bold: true)).foregroundStyle(tone.amber)
            Text(card.kind).font(.radio(12)).foregroundStyle(tone.dim)
            Text(card.state).font(.radio(14, bold: true)).fixedSize(horizontal: false, vertical: true)
            if card.speedKnots != nil || card.heading != nil {
                Rectangle().fill(tone.line).frame(height: 1)
                HStack { cell("SPEED", card.speedKnots.map { "\(Int($0.rounded())) kn" }); cell("HEADING", card.heading.map { String(format: "%03d°", Int($0.rounded()) % 360) }) }
                if card.fuel != nil { HStack { cell("FUEL", card.fuel.map { "\(Int(($0 * 100).rounded()))%" }); cell("CREW TIME LEFT", card.crewHours.map { String(format: "%.1f h", $0) }) } }
            }
            Text(card.source).font(.radio(11.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(tone.text).padding(9).frame(width: 196, alignment: .leading)
        .background(tone.back.opacity(0.96), in: RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(0.13), lineWidth: 0.8))
        .overlay(alignment: .topTrailing) { Button(action: close) { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(tone.text).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Close").accessibilityIdentifier("card-close") }
        .contentShape(Rectangle()).onTapGesture {}
        .accessibilityElement(children: .contain).accessibilityIdentifier("ship-card")
    }
    @ViewBuilder private var picture: some View {
        if card.ship == .kayak { Image(uiImage: Art.load("card-kayak", "png")).resizable().scaledToFit().padding(5) }
        else { Image(uiImage: Art.load("card-boat", "png")).resizable().scaledToFit().padding(5).saturation(card.ship == .ours ? 1 : 0) }
    }
    private func cell(_ a: String, _ b: String?) -> some View { VStack(alignment: .leading, spacing: 0) { Text(a).font(.radio(10)).foregroundStyle(tone.dim); Text(b ?? "").font(.radio(17, bold: true)).monospacedDigit() }.frame(maxWidth: .infinity, alignment: .leading) }
}
