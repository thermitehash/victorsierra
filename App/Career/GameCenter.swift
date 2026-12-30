import GameKit
import StationCore

/// The weekly leaderboard. Everything works without it: scores are kept on the phone first and sent when they can be.
@MainActor @Observable
final class GameCenter: NSObject, GKGameCenterControllerDelegate {
    /// Must be made in App Store Connect with the same name, as a board that starts over every Monday at 08:00 UTC.
    /// Leave the score range empty there. A wrong range drops scores without a word.
    static let board = "com.thermitehash.victorsierra.weekly"
    /// The boards for the whole game, which never start over. `Standings` says what each counts. Made in App Store Connect with the same names.
    static let career = "com.thermitehash.victorsierra.career", bestYear = "com.thermitehash.victorsierra.bestyear", madeItCount = "com.thermitehash.victorsierra.efficiency"
    /// Heather: "Should event season be an annual board that resets?" Apple's own resets go up to 30 days, so every year has a board of its own.
    /// Make next year's in App Store Connect each December, with the year at the end. The game needs no change. Without it, sending fails quietly.
    static func season(_ year: Int) -> String? { year < 2027 ? nil : "com.thermitehash.victorsierra.events\(year)" }
    /// The link to this week's event, and friends playing it against each other. Both need iOS 26, and older iPhones do without.
    /// Must be made in App Store Connect with the same names. Tied to the weekly board, and the challenge not repeatable, so it is one try there too.
    /// SOURCE: Apple, "Creating activities for your game" and "Choosing a leaderboard for your challenges".
    static let activity = "com.thermitehash.victorsierra.event", challenge = "com.thermitehash.victorsierra.event.challenge"
    private(set) var isSignedIn = false
    /// Whether Game Center has the challenge to offer. It hides the button until then.
    private(set) var hasChallenge = false
    /// Opens the event page. Set before signing in, because a link can start the game.
    @ObservationIgnored var openEvent: () -> Void = {}
    /// Apple's sign-in page, kept until the player asks for the leaderboard. It never appears by itself.
    @ObservationIgnored private var signIn: UIViewController?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var isSending = false
    @ObservationIgnored private var isWanted = false
    @ObservationIgnored private var wantsAll = false
    /// The LinkListener, kept here for as long as the game runs. A plain NSObject because iOS 17 doesn't know its type.
    @ObservationIgnored private var links: NSObject?

    func start(_ whenReady: @escaping () -> Void) {
        guard !hasStarted else { return }; hasStarted = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] page, _ in
            Task { @MainActor in
                guard let self else { return }
                self.signIn = page; self.isSignedIn = GKLocalPlayer.local.isAuthenticated
                if self.isSignedIn { GKAccessPoint.shared.isActive = false; self.listen(); whenReady(); if self.isWanted { self.isWanted = false; self.show(all: self.wantsAll) } }
            }
        }
    }
    /// Hears from links, and asks whether there is a challenge to offer.
    private func listen() {
        guard #available(iOS 26, *) else { return }
        let l = links as? LinkListener ?? LinkListener(self); links = l
        GKLocalPlayer.local.unregisterListener(l); GKLocalPlayer.local.register(l)
        Task { @MainActor in hasChallenge = ((try? await GKChallengeDefinition.all) ?? []).contains { $0.identifier == Self.challenge } }
    }
    /// Apple's own page for inviting friends to play this week's event.
    func inviteFriends() {
        guard #available(iOS 26, *), hasChallenge else { return }
        Task { @MainActor in await GKAccessPoint.shared.trigger(challengeDefinitionID: Self.challenge) }
    }
    /// What a link opens. False for one this version doesn't know.
    func follow(link id: String) -> Bool {
        guard id == Self.activity else { return false }
        openEvent(); return true
    }
    /// Opens the weekly board or the list of all of them, or the sign-in page first. False when Game Center is turned off for this app or phone.
    @discardableResult
    func show(all: Bool = false) -> Bool {
        guard let top = Self.top else { return false }
        wantsAll = all
        if isSignedIn { let v = all ? GKGameCenterViewController(state: .leaderboards) : GKGameCenterViewController(leaderboardID: Self.board, playerScope: .global, timeScope: .allTime); v.gameCenterDelegate = self; top.present(v, animated: true); return true }
        guard let signIn else { return false }
        isWanted = true; top.present(signIn, animated: true); return true
    }
    /// A score only goes to the week that is open now, so the caller must not send one from an earlier week.
    func send(_ score: Int, sent: @escaping () -> Void) {
        guard isSignedIn, !isSending else { return }; isSending = true
        Task { @MainActor in
            defer { isSending = false }
            do { try await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [Self.board]); sent() } catch { print("Could not send the weekly score: \(error.localizedDescription)") }
        }
    }
    /// What each board was last sent since the game was opened. Game Center keeps the best, so sending one again does no harm.
    @ObservationIgnored private var standings: [String: Int] = [:]
    func send(standings new: [String: Int]) {
        guard isSignedIn else { return }
        for (id, n) in new where standings[id] != n {
            standings[id] = n
            Task { @MainActor in
                do { try await GKLeaderboard.submitScore(n, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [id]) } catch { standings[id] = nil; print("Could not send to \(id): \(error.localizedDescription)") }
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

/// Apart from GameCenter because Apple's listener for links needs iOS 26, and the game runs from iOS 17.
@available(iOS 26, *)
final class LinkListener: NSObject, GKLocalPlayerListener {
    @MainActor private weak var center: GameCenter?
    @MainActor init(_ center: GameCenter) { self.center = center }
    /// The player tapped Play in the Games app, in a challenge or in an invitation.
    nonisolated func player(_ player: GKPlayer, wantsToPlay activity: GKGameActivity) async -> Bool {
        let id = activity.activityDefinition.identifier
        return await MainActor.run { center?.follow(link: id) ?? false }
    }
}
