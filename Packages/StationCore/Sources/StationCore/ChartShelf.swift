import Foundation

/// Where the phone keeps the squares it has drawn. There is room for two charts: the station's, which stays until the station changes, and the one a
/// weekly event or a trial case needs, which stays until another place is needed. Nothing here can be lost for good: whatever is missing is drawn again.
public struct ChartShelf: Sendable {
    public enum Use: String, CaseIterable, Sendable { case station, event }
    public let root: URL
    public init(root: URL) { self.root = root }

    /// The folder for one chart. The version is in its name, so an app with another chart never shows an old square.
    public func folder(_ place: String, version: String, use: Use) -> URL { root.appendingPathComponent(use.rawValue).appendingPathComponent("\(place)-\(version)") }

    /// Makes the folder ready and clears away any other chart kept for the same use. Squares that are there already stay.
    public func open(_ place: String, version: String, use: Use) throws -> URL {
        let f = FileManager.default, u = folder(place, version: version, use: use), shelf = u.deletingLastPathComponent()
        // An event was played at the place that is now the station: its chart moves over.
        let away = folder(place, version: version, use: .event)
        if use == .station, !f.fileExists(atPath: u.path), f.fileExists(atPath: away.path) { try? f.createDirectory(at: shelf, withIntermediateDirectories: true); try? f.moveItem(at: away, to: u) }
        try f.createDirectory(at: u, withIntermediateDirectories: true)
        // They can be drawn again at any time, so they take no room in the phone's backup. They aren't in the caches folder, because the phone empties that by itself.
        var r = root, v = URLResourceValues(); v.isExcludedFromBackup = true; try? r.setResourceValues(v)
        for other in (try? f.contentsOfDirectory(at: shelf, includingPropertiesForKeys: nil)) ?? [] where other.lastPathComponent != u.lastPathComponent { try? f.removeItem(at: other) }
        return u
    }
    public static func file(_ s: ChartSquare, in folder: URL) -> URL { folder.appendingPathComponent("\(s.level)-\(s.column)-\(s.row).heic") }

    /// The squares still to be drawn, in the same order. A look at the folder once is much quicker than one for every file.
    public static func missing(_ squares: [ChartSquare], in folder: URL) -> [ChartSquare] {
        let there = Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
        return squares.filter { !there.contains(file($0, in: folder).lastPathComponent) }
    }
    /// All of a file or none of it, even if the app is closed in the middle. A folder that was cleared away meanwhile isn't made again.
    public static func save(_ data: Data, as s: ChartSquare, in folder: URL) throws { try (data + end).write(to: file(s, in: folder), options: .atomic) }
    /// Stands at the end of every file kept here: an empty box, which readers of HEIC pass over. A picture whose file was cut off can still open, with a part of it missing, so opening it proves nothing.
    private static let end = Data([0, 0, 0, 12]) + Data("freeADRF".utf8)
    /// Whether a file is there to its last byte.
    public static func isWhole(_ u: URL) -> Bool {
        guard let h = try? FileHandle(forReadingFrom: u) else { return false }; defer { try? h.close() }
        guard let n = try? h.seekToEnd(), n > UInt64(end.count), (try? h.seek(toOffset: n - UInt64(end.count))) != nil else { return false }
        return (try? h.readToEnd()) == end
    }
}
