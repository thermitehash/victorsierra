import StationCore
import SwiftUI

/// How the player gives each order, over every finished case. The same order is the same at every station, so it can be compared from one to the next
/// (Heather: "make stats easier to track over time as same orders are literally the same").
struct StatsPage: View {
    let tone: Tone
    @Environment(GameModel.self) private var model
    @State private var station: Coast.ID?
    @State private var open: OrderStats.Subject?
    var body: some View {
        let s = model.orderStats, stations = Coast.ID.allCases.filter { c in s.played.contains { $0.station == c } }
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                if s.played.isEmpty {
                    Text("Nothing here yet. Your orders are kept with each case you finish from now on.").font(.radio(14)).fixedSize(horizontal: false, vertical: true).padding(.top, 6).accessibilityIdentifier("statsEmpty")
                } else {
                    Text("How long into a case you usually first give each order. Tap one to compare cases.").font(.radio(12.5)).foregroundStyle(tone.dim).fixedSize(horizontal: false, vertical: true)
                    if stations.count > 1 {
                        let all: [Coast.ID?] = [nil] + stations.map { $0 }
                        Row(title: station.map { StationSheet.at($0).name } ?? "All stations", note: "Tap to change", tone: tone, id: "stats-station") { station = all[(all.firstIndex(of: station) ?? 0) + 1 < all.count ? (all.firstIndex(of: station) ?? 0) + 1 : 0]; open = nil }
                    }
                    ForEach(s.subjects(at: station), id: \.family) { group in
                        Text(group.family.title.uppercased()).font(.radio(12, bold: true)).foregroundStyle(tone.dim).padding(.top, 5).accessibilityAddTraits(.isHeader)
                        ForEach(group.subjects, id: \.self) { x in if let r = s.row(x, at: station) { line(x, r, s) } }
                    }
                }
            }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }.modifier(MoreBelow()).accessibilityIdentifier("stats")
    }
    @ViewBuilder private func line(_ x: OrderStats.Subject, _ r: OrderStats.Row, _ s: OrderStats) -> some View {
        Button { open = open == x ? nil : x } label: {
            HStack(spacing: 7) {
                VStack(alignment: .leading, spacing: 0) { Text(x.title).font(.radio(14.5, bold: true)); Text(Self.words(r)).font(.radio(11.5)).foregroundStyle(tone.dim) }
                Spacer(minLength: 4)
                Text(Self.time(r.usual)).font(.radio(15, bold: true)).foregroundStyle(tone.amber).fixedSize()
                Image(systemName: open == x ? "chevron.up" : "chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(tone.dim).accessibilityHidden(true)
            }.padding(.vertical, 3).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityIdentifier("stats-\(x.title)").accessibilityHint("Shows it by case")
        if open == x {
            ForEach(s.places(x).filter { station == nil || $0.station == station }, id: \.id) { p in
                HStack {
                    VStack(alignment: .leading, spacing: 0) { Text(p.kind.title).font(.radio(13)); Text("\(StationSheet.at(p.station).name), \(count(p.row.cases, "case"))").font(.radio(11)).foregroundStyle(tone.dim) }
                    Spacer(minLength: 4); Text(Self.time(p.row.usual)).font(.radio(13, bold: true)).fixedSize()
                }.padding(.leading, 14).padding(.vertical, 1).accessibilityElement(children: .combine)
            }
        }
        Rectangle().fill(tone.line).frame(height: 1)
    }
    /// "4 cases, 3 yes, 1 no".
    static func words(_ r: OrderStats.Row) -> String {
        ([count(r.cases, "case")] + (r.times > r.cases ? ["given \(r.times) times"] : []) + [(r.yes, "yes"), (r.no, "no"), (r.cameBack, "came back with something")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }).joined(separator: ", ")
    }
    static func time(_ s: Double) -> String {
        let m = Int((s / 60).rounded()); return s < 45 ? "right away" : m < 60 ? "\(max(m, 1)) min" : "\(m / 60) h \(m % 60) min"
    }
}
extension GameModel {
    var orderStats: OrderStats { OrderStats(career.records.map { .init(station: $0.coast ?? .ludington, kind: $0.kind ?? .kayak, orders: $0.orders ?? []) }) }
}
