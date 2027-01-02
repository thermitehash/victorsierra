import SwiftUI
import StationCore

/// What stands for an asset: its own model seen from the side, or the painting of the aircraft.
struct AssetPicture: View {
    let asset: StationAsset
    var body: some View {
        if let m = asset.model { (Fleet.portrait(.init(model: m, paint: asset.paint)) ?? Art.cardBoat).resizable().scaledToFit() }
        else { Art.cardAircraft(asset.name).resizable().scaledToFit() }
    }
}

/// How many boats and aircraft a station has or can ask for. A tap lists them.
struct AssetStrip: View {
    let posting: Posting
    var isSmall = false
    let act: () -> Void
    var body: some View {
        let boats = posting.boats, air = posting.aircraft
        Button(action: act) {
            HStack(spacing: isSmall ? 5 : 0) {
                if let b = boats.first { cell(b, boats.count, boats.count == 1 ? "boat" : "boats") }
                if !isSmall, !boats.isEmpty, !air.isEmpty { Rectangle().fill(.white.opacity(0.18)).frame(width: 1).padding(.vertical, 6) }
                if let a = air.first { cell(a, air.count, "aircraft") }
                Image(systemName: "chevron.right").font(.system(size: isSmall ? 11 : 13, weight: .bold)).foregroundStyle(Tone.menu.dim)
            }.padding(.leading, 6).padding(.trailing, 9).padding(.vertical, isSmall ? 0 : 6).frame(maxWidth: .infinity).frame(height: isSmall ? 40 : nil)
                .background(Glass(corner: 8)).contentShape(Rectangle())
        }.buttonStyle(MenuPress()).accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
            .accessibilityLabel("\(boats.count) boat\(boats.count == 1 ? "" : "s"), \(air.count) aircraft").accessibilityHint("Lists them").accessibilityIdentifier("assets")
    }
    @ViewBuilder private func cell(_ a: StationAsset, _ n: Int, _ word: String) -> some View {
        let number = Text("\(n)").font(.radio(isSmall ? 17 : 19, bold: true)).foregroundStyle(MenuInk.sand)
        if isSmall { HStack(spacing: 4) { picture(a, 46, 22); number }.frame(maxWidth: .infinity) } else {
            VStack(spacing: 2) { picture(a, 104, 42); HStack(alignment: .firstTextBaseline, spacing: 4) { number; Text(word).font(.radio(14)).foregroundStyle(.white) } }.frame(maxWidth: .infinity)
        }
    }
    /// A boat's picture is a square that the boat fills only in the middle, a little above the center, so it is drawn larger than its place.
    private func picture(_ a: StationAsset, _ w: CGFloat, _ h: CGFloat) -> some View {
        let side = h * 2.8
        return Group { if a.isAircraft { AssetPicture(asset: a) } else { AssetPicture(asset: a).frame(width: side, height: side).offset(y: side * 0.11) } }.frame(width: w, height: h)
    }
}

/// Every boat and aircraft of a station, each with its picture, its type, whose it is and its figures.
struct AssetsStage: View {
    let posting: Posting, size: CGSize, k: CGFloat
    @Environment(GameModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let isNight = model.isNight(system: scheme == .dark), back = model.careerPage.flatMap { model.careerKeys($0).first }
        ZStack(alignment: .topLeading) {
            StationPicture(coast: posting.coast ?? .ludington, isNight: isNight, size: size).overlay { MenuStage.Sea.deep.opacity(0.62) }
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 14) {
                    if let back { MenuBack(title: back.title, act: back.act) }
                    VStack(alignment: .leading, spacing: -1) {
                        Text("Boats and aircraft").font(.radio(20, bold: true)).accessibilityAddTraits(.isHeader)
                        Text(posting.name).font(.printed(15)).italic().foregroundStyle(MenuInk.sand)
                    }.foregroundStyle(.white)
                }
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 2), spacing: 7) { ForEach(posting.fleet) { AssetCard(asset: $0, isNight: isNight) } }
                }.scrollBounceBehavior(.basedOnSize)
            }.padding(.horizontal, MenuStage.edge - 6).padding(.vertical, 12).scaled(size, k)
        }.accessibilityElement(children: .contain).accessibilityIdentifier("station-assets")
    }
}

private struct AssetCard: View {
    let asset: StationAsset, isNight: Bool
    var body: some View {
        let tone = Tone.menu
        HStack(spacing: 0) {
            scene.containerRelativeFrame(.horizontal) { w, _ in min(146, w * 0.185) }
            VStack(alignment: .leading, spacing: 1) {
                Text(asset.name).font(.radio(17, bold: true)).foregroundStyle(.white)
                Text(asset.type).font(.radio(12.5)).foregroundStyle(.white)
                Text(asset.whose).font(.radio(11.5)).foregroundStyle(asset.isOurs ? MenuInk.sand : tone.dim)
                Spacer(minLength: 2)
                // A small phone has the same figures, closer together.
                ViewThatFits(in: .horizontal) { facts(isTight: false); facts(isTight: true) }
            }.lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 10).padding(.vertical, 7).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }.frame(height: 101).background(tone.key).clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityElement(children: .ignore).accessibilityLabel(asset.spoken).accessibilityIdentifier("asset-\(asset.id)")
    }
    private func facts(isTight: Bool) -> some View {
        HStack(alignment: .top, spacing: isTight ? 6 : 11) {
            ForEach(asset.facts, id: \.name) { f in
                VStack(alignment: .leading, spacing: 0) { Text(f.name).font(.radio(isTight ? 9.7 : 10.5)).foregroundStyle(Tone.menu.dim); Text(isTight ? f.short : f.value).font(.radio(isTight ? 12.5 : 13.5, bold: true)).foregroundStyle(.white) }
            }
        }.fixedSize()
    }
    /// The boat on the water, or the aircraft in the sky.
    private var scene: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, side = w * 1.2, middle = h / 2 + side * 0.1
            ZStack {
                if asset.isAircraft {
                    LinearGradient(colors: [Color(red: 0.36, green: 0.56, blue: 0.66), Color(red: 0.66, green: 0.77, blue: 0.81)], startPoint: .top, endPoint: .bottom)
                    AssetPicture(asset: asset).frame(width: w * 0.93)
                } else {
                    LinearGradient(colors: [Color(red: 0.25, green: 0.44, blue: 0.52), Self.sea], startPoint: .top, endPoint: .bottom)
                    AssetPicture(asset: asset).frame(width: side, height: side).position(x: w / 2, y: middle)
                    Wave(side: side, middle: middle, isClosed: true).fill(Self.sea.opacity(0.9)); Wave(side: side, middle: middle, isClosed: false).stroke(Color(red: 0.91, green: 0.96, blue: 0.96).opacity(0.85), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }.frame(width: w, height: h).overlay { if isNight { Color(red: 0.42, green: 0.47, blue: 0.60).blendMode(.multiply) } }.clipped()
        }
    }
    private static let sea = Color(red: 0.09, green: 0.29, blue: 0.37)
    /// Where the hull meets the water. Every model is drawn at one length, so the same line, measured on `Fleet.portrait`, fits them all.
    private struct Wave: Shape {
        let side: CGFloat, middle: CGFloat, isClosed: Bool
        func path(in r: CGRect) -> Path {
            var p = Path(); let n = 48, inset = isClosed ? 0.0 : 4.0
            for i in 0...n {
                let u = Double(i) / Double(n), x = inset + (r.width - 2 * inset) * u, t = (x - r.width / 2) / side + 0.32, y = middle + side * (0.056 - 0.19 * t * t) + 0.8 * sin(u * 40)
                if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
            }
            if isClosed { p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: 0, y: r.maxY)); p.closeSubpath() }
            return p
        }
    }
}
