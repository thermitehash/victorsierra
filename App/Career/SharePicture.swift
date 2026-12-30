import SwiftUI
import StationCore

/// A picture of the player's year to send to friends. It holds only the ship, flags, weeks and rank: never a score, a case or what became of anyone.
struct YearPicture: Transferable, Sendable {
    let year: EventYear, inARow: Int?, rank: Rank
    static let size = CGSize(width: 1080, height: 1080)

    static var transferRepresentation: some TransferRepresentation {
        // Drawn only when the player picks where to send it.
        DataRepresentation(exportedContentType: .jpeg) { try await $0.jpeg() }.suggestedFileName("victor-sierra-year.jpg")
    }
    struct NoPicture: Error {}
    @MainActor func jpeg() throws -> Data {
        let r = ImageRenderer(content: YearCard(picture: self)); r.scale = 1; r.isOpaque = true
        guard let d = r.uiImage?.jpegData(compressionQuality: 0.9) else { throw NoPicture() }
        return d
    }
    var words: String {
        let n = year.weeks.count, flags = min(n, SignalFlag.all.count), all = SignalFlag.all.count
        let s = year.isDressed ? "My ship is fully dressed for \(year.year), with all \(all) flags flying. \(AppInfo.storeName)" : "\(flags) of \(all) flags on my ship for \(year.year), one for each weekly rescue case I finished. \(AppInfo.storeName)"
        return AppInfo.gameLink.map { "\(s) \($0.absoluteString)" } ?? s
    }
}

/// The share sheet's own button, dressed as one of the radio's rows.
struct ShareRow: View {
    let picture: YearPicture, tone: Tone
    var body: some View {
        ShareLink(item: picture, message: Text(verbatim: picture.words), preview: SharePreview("My ship in \(AppInfo.storeName)", image: YearArt.ship)) {
            HStack(spacing: 7) {
                Image(systemName: "square.and.arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(tone.amber).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) { Text("Share your ship").font(.radio(15, bold: true)).foregroundStyle(tone.text); Text("A picture with your flags, weeks and rank").font(.radio(11.5)).foregroundStyle(tone.dim) }
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 34, alignment: .leading).padding(.horizontal, 8).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 3).fill(tone.key))
        }.buttonStyle(.plain).accessibilityIdentifier("share-year")
    }
}

/// The picture itself, 1080 points square and drawn at one pixel a point.
struct YearCard: View {
    let picture: YearPicture
    var body: some View {
        let y = picture.year, tone = Tone(night: false), k = 1080.0 / 1046
        ZStack(alignment: .topLeading) {
            DressedShip(flags: y.weeks.count, scale: k, showsRest: false).frame(width: 1080, height: 790, alignment: .topLeading).clipped()
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Dressing ship, \(y.year)").font(.printed(58)).foregroundStyle(Color(red: 0.12, green: 0.18, blue: 0.22))
                Text("One flag for each weekly rescue case").font(.plot(28, bold: true)).foregroundStyle(Color(red: 0.18, green: 0.27, blue: 0.31))
            }.padding(.leading, 56).padding(.top, 44)
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) { Text(AppInfo.storeName.uppercased()).font(.radio(60, bold: true)).foregroundStyle(tone.amber); Spacer(); Text("A rescue command game").font(.radio(32)).foregroundStyle(tone.dim) }
                Rectangle().fill(tone.line).frame(height: 2)
                HStack(alignment: .top, spacing: 24) {
                    part(y.isDressed ? "Fully dressed" : "\(y.weeks.count) of \(SignalFlag.all.count)", y.isDressed ? "All \(SignalFlag.all.count) flags" : "Flags, one for each week", tone)
                    if let n = picture.inARow, n > 1 { part("\(n)", "Weeks in a row", tone) }
                }
                HStack(spacing: 14) { Insignia(rank: picture.rank, height: 50); Text(picture.rank.name).font(.radio(36)).foregroundStyle(tone.text) }
            }.padding(.horizontal, 56).padding(.top, 24).frame(width: 1080, height: 332, alignment: .topLeading).background(tone.back).offset(y: 748)
        }.frame(width: 1080, height: 1080, alignment: .topLeading).clipped().environment(\.colorScheme, .light)
    }
    private func part(_ a: String, _ b: String, _ tone: Tone) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(a).font(.radio(54, bold: true)).foregroundStyle(tone.text); Text(b).font(.radio(28)).foregroundStyle(tone.dim) }.lineLimit(1).fixedSize().frame(maxWidth: .infinity, alignment: .leading)
    }
}
