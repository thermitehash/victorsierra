import GameKit
import StationCore

/// The daily and weekly leaderboards. Everything works without it: scores are kept on the phone first and sent when they can be.
@MainActor @Observable
final class GameCenter: NSObject, GKGameCenterControllerDelegate {
    /// Each must be made in App Store Connect with the same name, as a board that starts over: the daily one every day at 08:00 UTC,
    /// the weekly one every Monday at 08:00 UTC. Leave the score range empty there. A wrong range drops scores without a word.
    enum Board: String { case daily = "com.thermitehash.victorsierra.daily", weekly = "com.thermitehash.victorsierra.weekly" }
    private(set) var isSignedIn = false
    /// Apple's sign-in page, kept until the player asks for the leaderboard. It never appears by itself.
    @ObservationIgnored private var signIn: UIViewController?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var sending: Set<Board> = []
    @ObservationIgnored private var wanted: Board?

    func start(_ whenReady: @escaping () -> Void) {
        guard !hasStarted else { return }; hasStarted = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] page, _ in
            Task { @MainActor in
                guard let self else { return }
                self.signIn = page; self.isSignedIn = GKLocalPlayer.local.isAuthenticated
                if self.isSignedIn { GKAccessPoint.shared.isActive = false; whenReady(); if let w = self.wanted { self.wanted = nil; self.show(w) } }
            }
        }
    }
    /// Opens a board, or the sign-in page first. False when Game Center is turned off for this app or phone.
    @discardableResult
    func show(_ b: Board) -> Bool {
        guard let top = Self.top else { return false }
        if isSignedIn { let v = GKGameCenterViewController(leaderboardID: b.rawValue, playerScope: .global, timeScope: .allTime); v.gameCenterDelegate = self; top.present(v, animated: true); return true }
        guard let signIn else { return false }
        wanted = b; top.present(signIn, animated: true); return true
    }
    /// A score only goes to the board that is open now, so the caller must not send one from an earlier day.
    func send(daily: Int?, weekly: Int?, sent: @escaping (Board) -> Void) {
        guard isSignedIn else { return }
        for (b, score) in [(Board.daily, daily), (.weekly, weekly)] {
            guard let score, sending.insert(b).inserted else { continue }
            Task { @MainActor in
                defer { sending.remove(b) }
                do { try await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [b.rawValue]); sent(b) } catch { print("Could not send the \(b) score: \(error.localizedDescription)") }
            }
        }
    }
    nonisolated func gameCenterViewControllerDidFinish(_ v: GKGameCenterViewController) { Task { @MainActor in v.dismiss(animated: true) } }
    private static var top: UIViewController? {
        var v = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
        while let p = v?.presentedViewController { v = p }
        return v
    }
}
