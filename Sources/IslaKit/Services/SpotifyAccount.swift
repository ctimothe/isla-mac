import AppKit
import CryptoKit
import OSLog

/// The one Spotify feature that has no local API: Liked Songs.
///
/// Every scriptable route was probed and is dead — the AppleScript `starred`
/// property errors on read and write both, a corpse left in the dictionary —
/// so saving a track goes the way Spotify actually sanctions: the Web API,
/// authorized once by the user in their browser with PKCE. No client secret
/// exists anywhere; the tokens live in the keychain, never in defaults; and
/// the only scopes requested are the library ones the heart needs.
@MainActor
final class SpotifyAccount: ObservableObject {
    static var shared: SpotifyAccount { sharedOverride ?? live }
    private static let live = SpotifyAccount()

    /// A seam for the headless visual lab, never set by the app. Settings and
    /// the lock card read `shared` from deep inside the view tree, and the
    /// live account's first read goes to the person's own keychain and
    /// support folder. Set before anything asks for `shared`, an isolated
    /// account stands in and the live one is never even built — it is lazy.
    static var sharedOverride: SpotifyAccount?

    /// The registration made for this install — created in the user's own
    /// Spotify developer dashboard, at their request, so Connect is one
    /// click. A client id is public information by design in PKCE: there is
    /// no secret to protect, the id only names the app on the consent page.
    /// A different id pasted into defaults still overrides it.
    static let builtInClientID = "358067117334450d8cd1c09f689ffeec"
    static let clientIDKey = "spotifyClientID"
    static let redirectURI = "isla://spotify-callback"

    @Published private(set) var isConnected = false
    /// True once the API has refused a call for account reasons. The heart
    /// hides rather than lies.
    ///
    /// It clears on a successful call, on a disconnect, and on a new grant.
    /// It used to say only "on the next successful call", and none could
    /// happen: the hidden heart's own task was the only thing that asked, so
    /// one 403 blocked the account for the rest of the process — through a
    /// disconnect, and under a different account connected after it. Now a
    /// lookup asks again once `refusalCooldown` has passed, and the lock card
    /// keeps asking while the heart is hidden.
    @Published private(set) var apiBlocked = false {
        didSet {
            if !apiBlocked {
                refusal = nil
                blockedUntil = nil
            }
        }
    }
    /// When a refused account may be asked again. Nil while nothing is refused.
    private var blockedUntil: Date?
    /// Ten minutes: long enough that a refused account is not asked on every
    /// track change, short enough that one the developer has just listed in
    /// the dashboard starts working within a song or two.
    static let refusalCooldown: TimeInterval = 600
    /// Why, when Spotify said. Settings shows it so the missing heart has an
    /// explanation. Before, the heart vanished and nothing anywhere said why.
    @Published private(set) var refusal: Refusal?

    enum Refusal: Equatable {
        /// Spotify keeps an app in development mode until it is reviewed, and
        /// in that mode only accounts the developer listed by hand may use
        /// it. Every other account gets 403 "User not registered in the
        /// Developer Dashboard".
        case notRegistered
        /// Spotify named Premium. Since February 2026 that requirement sits on
        /// the developer who registered a Development Mode app — the built-in
        /// client is one — not on each person who signs in to it, so the
        /// explanation does not tell the listener to upgrade.
        case premiumRequired
        /// Anything else, with Spotify's own message when it sent one, so
        /// Settings says what Spotify said rather than a guess (2026-10-25).
        case other(String?)

        /// Read from the 403's own message, because the status alone cannot
        /// tell the two apart and the user can fix only one of them.
        static func from(_ body: Data?) -> Refusal {
            guard let body,
                  let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  let error = object["error"] as? [String: Any],
                  let original = error["message"] as? String
            else { return .other(nil) }
            let message = original.lowercased()
            if message.contains("not registered") { return .notRegistered }
            if message.contains("premium") { return .premiumRequired }
            return .other(SignInFailure.oneLine(original))
        }

        /// The note under the Spotify row: what it means for the listener.
        /// It used to describe the developer's registration, which nobody
        /// reading it can act on; that story is in the log.
        var explanation: String {
            switch self {
            case .notRegistered:
                return localized("Spotify limits Isla to invited accounts, and this one isn’t on the list. Playback still works.")
            case .premiumRequired:
                return localized("Spotify has turned off Liked Songs for Isla. Your account is fine.")
            case .other(let message?):
                return localized("Spotify said: %@", message)
            case .other(nil):
                return localized("Spotify refused this account.")
            }
        }

        /// For the log: which case, never more than Spotify's own message.
        var logName: String {
            switch self {
            case .notRegistered: return "notRegistered"
            case .premiumRequired: return "premiumRequired"
            case .other(let message): return "other(\(SignInFailure.loggable(message)))"
            }
        }
    }

    private func refuse(_ body: Data?) {
        refusal = Refusal.from(body)
        Log.spotify.notice("Web API refused the account (403): \(self.refusal?.logName ?? "-", privacy: .public)")
        apiBlocked = true
        blockedUntil = now().addingTimeInterval(Self.refusalCooldown)
    }

    /// Whether a lookup may go to the network: always while nothing is
    /// refused, and again once a refusal's cooldown has run out, so a fixed
    /// account recovers without a relaunch.
    private func mayAsk() -> Bool {
        guard apiBlocked, let blockedUntil else { return true }
        return now() >= blockedUntil
    }

    /// Back to a clean slate for whatever account comes next. Called by a
    /// disconnect and by a completed grant — never by a token refresh, which
    /// is the same account and would lift a refusal about once an hour.
    private func forgetRefusal() {
        apiBlocked = false
        tokenUnavailable = false
    }
    /// Track id → saved?, so hearts answer instantly and survive re-renders.
    ///
    /// A missing entry means "not asked yet or not answered", which is not the
    /// same as "not saved" — the heart must not claim a song is unliked just
    /// because the lookup has not landed.
    @Published private(set) var saved: [String: Bool] = [:]

    /// True when there is an account on file but no usable token for it — the
    /// keychain prompt was dismissed, a refresh could not get through, or a
    /// freshly refreshed token was refused as well. The heart hides rather
    /// than sitting there doing nothing when a user presses it, which is what
    /// it used to do. A grant Spotify has revoked outright is not this: that
    /// disconnects, and says so through `needsReconnect`.
    @Published private(set) var tokenUnavailable = false

    /// True once Spotify has answered a refresh with `invalid_grant` — the
    /// user removed Isla at spotify.com/account/apps, or the grant otherwise
    /// died — and the account has let go of it. Settings used to go on saying
    /// Connected over a dead grant, while every track change sent another
    /// refresh that could never succeed. Cleared by the next grant and by a
    /// deliberate disconnect.
    @Published private(set) var needsReconnect = false

    /// How the last sign-in attempt ended, when it ended without an account.
    /// Every one of these used to return silently, leaving Settings offering
    /// Connect as if the button had never been pressed. Nil while an attempt
    /// is pending, after a success, and before anything was tried.
    @Published private(set) var signInOutcome: SignInOutcome?

    /// Shows how a sign-in ended without running one, for the visual lab,
    /// which draws Spotify's own reason under the Connections row with no
    /// network. Does nothing outside a test process.
    func presentSignInForTests(_ outcome: SignInOutcome?) {
        guard PlayerBridge.isRunningTests else { return }
        signInOutcome = outcome
    }

    /// What went wrong on this Mac around a sign-in, as opposed to what Spotify
    /// answered (`signInOutcome`). One value, one inline note in Settings, no
    /// toast: the person acted on that row, so the row answers. Cleared on the
    /// next Connect press, and on a sign-in that completes.
    @Published private(set) var signInProblem: SignInProblem?

    enum SignInProblem: Equatable {
        /// `NSWorkspace.open` returned false: no browser took the consent URL.
        case browserDidNotOpen
        /// The import from the login keychain moved something, but not the
        /// refresh token, so no account came across. The Import row stays.
        case importIncomplete
        /// Spotify signed the person in and the tokens could be written
        /// nowhere — neither keychain nor file.
        case tokensNotSaved

        var explanation: String {
            switch self {
            case .browserDidNotOpen:
                return localized("Isla could not open your browser for Spotify sign-in.")
            case .importIncomplete:
                return localized("The account was not imported. Try again, or connect it anew.")
            case .tokensNotSaved:
                return localized("Spotify signed you in, but Isla could not save the account on this Mac.")
            }
        }
    }

    enum SignInOutcome: Equatable {
        /// Cancel was pressed on Spotify's consent page (`access_denied`).
        case cancelled
        /// The browser came back when no sign-in was pending — Isla was
        /// relaunched between Connect and approval, so the verifier that began
        /// the flow is gone and the code cannot be exchanged.
        case expired
        /// Spotify answered the callback with another error, or would not
        /// exchange the code it had just issued. It used to carry nothing, so
        /// every one of these read "did not finish" whatever Spotify had said
        /// (2026-10-25, the owner's own Connect).
        case failed(SignInFailure)
    }

    /// What Spotify said when a sign-in failed: where, the HTTP status of the
    /// token endpoint, and the OAuth `error` and `error_description` from the
    /// callback or the token endpoint's body. Never a code or a token.
    struct SignInFailure: Equatable {
        enum Stage: String {
            /// The consent page sent the browser back with an error.
            case consent
            /// The token endpoint would not exchange the code.
            case exchange
        }
        var stage: Stage
        /// The token endpoint's HTTP status; 0 when no HTTP answer came back,
        /// nil at the consent stage, which has none.
        var status: Int? = nil
        var error: String? = nil
        var detail: String? = nil

        /// The one line under the Spotify row: Isla's words, translated, for
        /// the cases it knows; Spotify's own words for the rest.
        var explanation: String {
            if stage == .exchange, status == 0 { return localized("Isla couldn’t reach Spotify.") }
            // Isla's own marker for a 200 whose body it could not decode
            // (`tokenRequest`), not anything Spotify said: it used to reach the
            // row as "Spotify said: unreadable_response".
            if error == "unreadable_response" {
                return localized("Spotify sign-in did not finish. Try connecting again.")
            }
            // The RFC 6749 §4.1.2.1 / §5.2 codes, in Isla's words and the
            // person's language. Spotify's description for them is for the
            // developer, and was drawn verbatim ("Spotify said: invalid_grant")
            // under the row. Only text Isla has no line for is Spotify's own.
            switch error {
            case "invalid_client": return localized("Spotify doesn’t recognize this version of Isla. Update Isla, or report the problem in About.")
            case "unauthorized_client": return localized("Spotify doesn’t allow Isla to sign in this way.")
            case "invalid_grant": return localized("The sign-in expired before it finished. Try Connect again.")
            case "invalid_scope": return localized("Spotify refused the permissions Isla asked for.")
            case "server_error": return localized("Spotify had a problem. Try again later.")
            case "temporarily_unavailable": return localized("Spotify is busy right now. Try again in a minute.")
            default: break
            }
            if let status, status >= 500, detail == nil {
                // `%ld`: `status` is a Swift Int, 64 bits wide.
                return localized("Spotify isn’t answering (HTTP %ld). Try again later.", status)
            }
            guard let said = (detail ?? error).flatMap({ Self.oneLine($0) }) else {
                return localized("Spotify sign-in did not finish. Try connecting again.")
            }
            if let status, stage == .exchange { return localized("Spotify said: %@ (HTTP %ld)", said, status) }
            return localized("Spotify said: %@", said)
        }

        /// Spotify's text as one bounded line: it is drawn under a row, and it
        /// is the one string here Isla did not write. Anything that could lay
        /// the line out differently from what it says goes: control characters
        /// and tabs become spaces, and the Unicode format characters (category
        /// Cf) go entirely — the bidi overrides U+202A–202E and U+2066–2069,
        /// which can make a line read backwards or hide what follows, and the
        /// zero-width ones U+200B–200F and U+FEFF, which hide text from a
        /// reader and from a log search alike. Whitespace is collapsed, then
        /// the line is capped. It used to cut newlines only, so a description
        /// could carry all of those into the row and the log.
        static func oneLine(_ text: String, limit: Int = 160) -> String? {
            var scalars = String.UnicodeScalarView()
            for scalar in text.unicodeScalars {
                switch scalar.properties.generalCategory {
                case .format: continue
                case .control, .lineSeparator, .paragraphSeparator: scalars.append(" ")
                default: scalars.append(scalar)
                }
            }
            let flat = String(scalars).split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard !flat.isEmpty else { return nil }
            return flat.count > limit ? String(flat.prefix(limit - 1)) + "…" : flat
        }

        /// What Spotify sent, made safe for the log: one line, at most 120
        /// characters, "-" when there is nothing. The log marks these fields
        /// `.public`, so nothing Spotify chose may reach it unsanitised or
        /// unbounded.
        static func loggable(_ text: String?) -> String {
            text.flatMap { oneLine($0, limit: 120) } ?? "-"
        }

        var logLine: String {
            "stage=\(stage.rawValue) status=\(status.map(String.init) ?? "-") error=\(Self.loggable(error)) description=\(Self.loggable(detail))"
        }
    }

    /// Liked Songs writes, one runner per track. A tap records where the heart
    /// should end up; the runner sends PUT or DELETE, one at a time, until
    /// Spotify's last answer matches the latest tap. Each tap used to be its
    /// own unordered task, so a quick double tap could have the DELETE arrive
    /// before the slower PUT — the song liked on Spotify under a hollow heart.
    private var desiredSaved: [String: Bool] = [:]
    private var savedWriters: [String: Task<Void, Never>] = [:]

    private var verifier: String?
    /// Random value tying a callback to the request that started it. Without
    /// one, any process that claims the `isla` URL scheme — schemes
    /// are first-come and shared on macOS — could hand the app an
    /// authorization code it never asked for, and the app would exchange it:
    /// textbook OAuth CSRF, which PKCE does not defend against.
    private var authorizationState: String?
    /// When the pending verifier and state were made, so Connect pressed again
    /// can keep them while they are young and replace them once they are not.
    private var pendingSince: Date?
    /// The refresh in flight, if any. Spotify rotates refresh tokens on use,
    /// so two concurrent refreshes with the same token invalidate each other:
    /// a heart tapped in the same beat as a track change silently disconnected
    /// the account. Everyone waits on the same one instead.
    private var refreshTask: Task<String?, Never>?
    /// Serializes keychain mutations against each other and against reads.
    /// They used to be three unordered detached tasks per store, which could
    /// interleave with a concurrent disconnect and leave a connected-looking
    /// account over an empty keychain.
    private let credentials: CredentialStore

    /// The session every Web-API call goes through. `PrivateNetwork.session`
    /// in production — no disk cache, no cookie jar (audit G-016) —
    /// substituted in tests so the whole request path runs without a network.
    /// The two Liked Songs calls used to name the shared session directly, so
    /// no test could ever reach them.
    private let session: URLSession
    /// The clock the refusal cooldown reads. `Date.init` in production; a
    /// test moves it ten minutes without waiting ten minutes.
    private let now: () -> Date
    /// Where Connect sends the consent page: the user's browser in
    /// production, a capture in tests, so the whole grant — state, callback,
    /// exchange — can run without opening anything.
    private let openURL: (URL) -> Bool

    /// True when an older build left an account in the login keychain that
    /// this build cannot see. Offered in Settings as a one-press import —
    /// never done automatically, because that read is the one thing here that
    /// can raise the login-password prompt.
    @Published private(set) var canImportLegacyAccount = false
    /// Where credentials are being kept, stated in Settings rather than
    /// guessed at. See `TokenStore`.
    @Published private(set) var storage: TokenStore.Backing = .keychain

    /// Internal, not private, so tests can stand up an isolated account —
    /// throwaway service, temporary directory, stubbed session — instead of
    /// touching the real one. Production always arrives through `shared`.
    init(
        credentials: CredentialStore? = nil,
        session: URLSession = PrivateNetwork.session,
        now: @escaping () -> Date = Date.init,
        openURL: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) }
    ) {
        let store = credentials ?? CredentialStore(service: "com.ctimothe.isla.spotify")
        self.credentials = store
        self.session = session
        self.now = now
        self.openURL = openURL
        // Read straight away, on every launch, with no flag guarding it —
        // because neither place this build can store a token asks the user
        // anything. The data-protection keychain answers the app that owns the
        // item, and a `0600` file answers its owner. The only store that ever
        // prompted was the legacy login keychain, and nothing reaches for that
        // unless somebody presses Import.
        Task { [store] in
            let connected = await store.read("refreshToken") != nil
            let backing = await store.backing()
            let legacy = connected ? false : await store.legacyAccountExists()
            self.isConnected = connected
            self.storage = backing
            self.canImportLegacyAccount = legacy
        }
    }

    /// Brings an account across from the login keychain, at the user's request.
    /// This is the one path that can ask for the login password, and it does so
    /// exactly once, because what it finds is rewritten where this build can
    /// read it without asking again.
    func importLegacyAccount() {
        signInProblem = nil
        Task { [credentials] in
            guard await credentials.importLegacy() else {
                // Said, and the row stays offered. It used to disappear on any
                // result, so an import that moved only an access token left the
                // person with no account and no way to try again.
                self.signInProblem = .importIncomplete
                return
            }
            self.isConnected = await credentials.read("refreshToken") != nil
            self.canImportLegacyAccount = false
            self.tokenUnavailable = false
        }
    }

    var clientID: String? {
        let value = UserDefaults.standard.string(forKey: Self.clientIDKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (value?.isEmpty ?? true) ? Self.builtInClientID : value
    }

    // MARK: - Authorization (PKCE)

    /// How long a Connect that has not been answered keeps its verifier and
    /// state. Ten minutes: enough to find a password manager, short enough that
    /// a tab abandoned at lunch cannot approve into an account hours later.
    static let pendingSignInLifetime: TimeInterval = 600

    func beginAuthorization() {
        guard let clientID else { return }
        // A pending sign-in is reused, not replaced. Connect pressed twice used
        // to rotate the verifier and state on the second press, so approving the
        // first browser tab failed the state check and returned silently — the
        // person did everything right and nothing happened. Both tabs now carry
        // the one state; the first approval consumes it and the other tab's
        // callback is dropped, which is correct. Several pending pairs keyed by
        // state would be more to keep and more to attack for the same outcome.
        let pendingVerifier: String, state: String
        if let kept = self.verifier, let keptState = authorizationState,
           let since = pendingSince, now().timeIntervalSince(since) < Self.pendingSignInLifetime {
            pendingVerifier = kept
            state = keptState
        } else {
            let raw = Data((0..<64).map { _ in UInt8.random(in: 0...255) })
            pendingVerifier = raw.base64URLEncoded()
            state = Data((0..<32).map { _ in UInt8.random(in: 0...255) }).base64URLEncoded()
            self.verifier = pendingVerifier
            authorizationState = state
            pendingSince = now()
        }
        let challenge = Data(SHA256.hash(data: Data(pendingVerifier.utf8))).base64URLEncoded()
        // A new attempt: whatever the last one ended in no longer describes
        // what is happening.
        signInOutcome = nil
        signInProblem = nil

        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            .init(name: "client_id", value: clientID),
            .init(name: "response_type", value: "code"),
            .init(name: "redirect_uri", value: Self.redirectURI),
            .init(name: "scope", value: "user-library-read user-library-modify"),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "code_challenge", value: challenge),
            .init(name: "state", value: state),
            // Documented in Spotify's authorization-code guide: the default,
            // false, lets a browser already signed in to Spotify skip the page
            // and reuse that account, so a reconnect after Disconnect could
            // never switch account. Connect is offered only while
            // disconnected, so the cost is one extra approval click, and in
            // exchange Spotify shows its "Not you?" switch.
            .init(name: "show_dialog", value: "true"),
        ]
        // `NSWorkspace.open` says whether it found a browser. That answer used
        // to be dropped, so a Mac with none made Connect do nothing and say
        // nothing.
        if openURL(components.url!) {
            Log.spotify.notice("Connect: consent page opened (client \(clientID == Self.builtInClientID ? "built-in" : "custom", privacy: .public))")
        } else {
            Log.spotify.error("Connect: no browser took the consent page")
            signInProblem = .browserDidNotOpen
        }
    }

    /// The browser lands back here through the app's URL scheme.
    func handleCallback(_ url: URL) {
        guard url.host == "spotify-callback" || url.path.contains("spotify-callback"),
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        else { return }
        // A pair kept past its lifetime is gone, the same as after a relaunch:
        // Connect only reuses a young one, so an old one must not answer either.
        if let since = pendingSince, now().timeIntervalSince(since) >= Self.pendingSignInLifetime {
            self.verifier = nil
            authorizationState = nil
            pendingSince = nil
        }
        guard let verifier, let expected = authorizationState else {
            // Nothing is pending, so nothing can be exchanged: most likely Isla
            // was relaunched between Connect and approval and the verifier went
            // with the old process. Said, because the user has just approved
            // something and deserves to know it did not take. Not said over a
            // working account, where this is far more likely a callback opened
            // twice after it already succeeded than a sign-in that was lost.
            Log.spotify.notice("Callback with no sign-in pending (relaunched, or a second callback)")
            // Only onto a blank row. A stray callback used to replace the
            // reason the last attempt ended in (`.failed`, `.cancelled`) with
            // "expired", hiding what the person had not yet read.
            if !isConnected, signInOutcome == nil { signInOutcome = .expired }
            return
        }
        // The callback has to name the request it answers, and that request has
        // to be one this app made and has not already consumed. One that does
        // not is not ours to report on, so it is dropped without a word.
        guard let returned = items.first(where: { $0.name == "state" })?.value,
              constantTimeEquals(returned, expected) else {
            Log.spotify.notice("Callback dropped: its state is not the pending sign-in's")
            return
        }
        // Single-use, both of them: a verifier or state left lying around is a
        // second chance for a callback nobody asked for.
        authorizationState = nil
        self.verifier = nil
        pendingSince = nil
        guard let code = items.first(where: { $0.name == "code" })?.value, let clientID else {
            // No code means Spotify sent an error instead. `access_denied` is
            // the Cancel button on the consent page; anything else is a
            // failure the user did not choose.
            let error = items.first(where: { $0.name == "error" })?.value
            if error == "access_denied" {
                Log.spotify.notice("Consent: cancelled on Spotify's page")
                signInOutcome = .cancelled
                return
            }
            let failure = SignInFailure(
                stage: .consent, error: error,
                detail: items.first(where: { $0.name == "error_description" })?.value
            )
            Log.spotify.error("Consent failed: \(failure.logLine, privacy: .public)")
            signInOutcome = .failed(failure)
            return
        }
        Log.spotify.notice("Consent approved; exchanging the code")
        Task {
            await exchange(code: code, verifier: verifier, clientID: clientID)
        }
    }

    /// Compares without leaking how far the match got through timing.
    private func constantTimeEquals(_ lhs: String, _ rhs: String) -> Bool {
        let a = Array(lhs.utf8), b = Array(rhs.utf8)
        guard a.count == b.count else { return false }
        var difference: UInt8 = 0
        for (x, y) in zip(a, b) { difference |= x ^ y }
        return difference == 0
    }

    private func exchange(code: String, verifier: String, clientID: String) async {
        // Percent-encoded, every one. These are interpolated into a
        // form-encoded body, and a value carrying `&`, `+` or `=` — legal in
        // an authorization code — would otherwise split the body into fields
        // that mean something else.
        let body = [
            "grant_type=authorization_code",
            "code=\(Self.formEncoded(code))",
            "redirect_uri=\(Self.formEncoded(Self.redirectURI))",
            "client_id=\(Self.formEncoded(clientID))",
            "code_verifier=\(Self.formEncoded(verifier))",
        ].joined(separator: "&")
        let result = await tokenRequest(body: body)
        guard case .tokens(let tokens) = result else {
            // Even `invalid_grant` here is only a failed sign-in — a code that
            // expired or was already spent — never a reason to touch the
            // account that may already be connected.
            let failure: SignInFailure
            switch result {
            case .refused(let status, let error, let detail):
                failure = SignInFailure(stage: .exchange, status: status, error: error, detail: detail)
            case .invalidGrant(let detail):
                failure = SignInFailure(stage: .exchange, status: 400, error: "invalid_grant", detail: detail)
            case .tokens:
                return
            }
            Log.spotify.error("Token exchange failed: \(failure.logLine, privacy: .public)")
            signInOutcome = .failed(failure)
            return
        }
        Log.spotify.notice("Token exchange succeeded")
        let generation = credentialGeneration
        await store(tokens)
        // A new grant is Spotify's fresh answer about this account. Whatever
        // it refused before, under this account or the last one, no longer
        // stands; the next lookup finds out again. Skipped when a disconnect
        // overtook the write, which has cleared it already.
        if credentialGeneration == generation {
            forgetRefusal()
            signInOutcome = nil
            if isConnected { await checkAccess() }
        }
    }

    /// One Web-API call right after a grant, so a refusal is known while the
    /// person is still looking at Connect. Development Mode admits only the
    /// accounts the developer listed and answers every other one 403 "User
    /// not registered in the Developer Dashboard" — but only on the first
    /// Web-API call, which used to wait for a Spotify track to play: the
    /// sign-in looked fine and the heart simply never came. `GET /v1/me` needs
    /// no scope beyond the grant, and nothing it returns is kept.
    private func checkAccess() async {
        guard let url = URL(string: "https://api.spotify.com/v1/me") else { return }
        switch await send({ Self.bearer(url, $0) }) {
        case .answered(let status, let data):
            if status == 403 { return refuse(data) }
            if (200..<300).contains(status) {
                apiBlocked = false
                Log.spotify.notice("Access check: the Web API answers this account")
            } else {
                Log.spotify.notice("Access check: HTTP \(status, privacy: .public)")
            }
        case .noToken:
            Log.spotify.error("Access check: no usable token")
        case .unreachable:
            Log.spotify.notice("Access check: Spotify unreachable")
        case .overtaken:
            return
        }
    }

    /// `application/x-www-form-urlencoded` escaping: everything outside the
    /// unreserved set, and a space as `%20` rather than `+`.
    static func formEncoded(_ value: String) -> String {
        let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
    }

    private struct Tokens: Decodable {
        let access_token: String
        let refresh_token: String?
        let expires_in: Int
    }

    /// What the token endpoint said, kept apart because the two failures mean
    /// opposite things. Every non-200 used to collapse into nil, so a grant
    /// the user had revoked looked exactly like a café with no Wi-Fi — and
    /// since only the first may disconnect, neither did.
    private enum TokenResult {
        case tokens(Tokens)
        /// OAuth's `invalid_grant`: the refresh token (or code) is dead and
        /// asking again cannot help. Spotify's description travels with it.
        case invalidGrant(String?)
        /// Anything else — offline (status 0), a 5xx, a malformed body, any
        /// other 400 — with what Spotify said, for the sign-in's one line and
        /// the log. Never disconnects: the next attempt may well work.
        case refused(status: Int, error: String?, detail: String?)
    }

    private func tokenRequest(body: String) async -> TokenResult {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(body.utf8)
        guard let (data, response) = try? await session.data(for: request) else {
            return .refused(status: 0, error: nil, detail: nil)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 200 {
            guard let tokens = try? JSONDecoder().decode(Tokens.self, from: data) else {
                return .refused(status: status, error: "unreadable_response", detail: nil)
            }
            return .tokens(tokens)
        }
        // RFC 6749 §5.2: an error response is a 400 whose JSON body names the
        // error. Only that exact code counts, so a Spotify outage that happens
        // to answer 400 with some other body never signs anyone out.
        let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let error = object?["error"] as? String
        let detail = object?["error_description"] as? String
        if status == 400, error == "invalid_grant" { return .invalidGrant(detail) }
        return .refused(status: status, error: error, detail: detail)
    }

    private func store(_ tokens: Tokens) async {
        let generation = credentialGeneration
        let expiry = String(Date().timeIntervalSince1970 + Double(tokens.expires_in) - 60)
        let backing = await credentials.storeTokens(
            access: tokens.access_token,
            refresh: tokens.refresh_token,
            expiresAt: expiry
        )
        // Re-checked after the hop, not only before it. A disconnect landing
        // while the write was in flight would otherwise leave the account
        // showing as connected on top of a keychain it had just cleared.
        //
        // Overtaken means only "do not claim to be connected". Clearing here
        // instead would be worse than the bug it fixes: by the time this
        // resumes the user may have reconnected, and the disconnect's own
        // `clear()` is already queued behind this write on the same actor — so
        // wiping again would delete the *new* session's tokens.
        guard credentialGeneration == generation else { return }
        // Keychain and file both refusing the write used to be dropped on the
        // floor, and the account went on claiming to be connected over tokens
        // that would be gone at the next launch. Not claimed now, and said.
        guard Self.connectedAfterStore(refreshBacking: backing) else {
            Log.spotify.error("Tokens could not be stored anywhere")
            signInProblem = .tokensNotSaved
            return
        }
        Log.spotify.notice("Tokens stored (\(String(describing: backing), privacy: .public))")
        signInProblem = nil
        isConnected = true
        canImportLegacyAccount = false
        // Tokens Spotify just issued are proof the account works.
        needsReconnect = false
    }

    /// Whether a sign-in may call itself connected, given where the write of
    /// the refresh token landed. Pure, so the rule is tested without a keychain.
    static func connectedAfterStore(refreshBacking: TokenStore.Backing) -> Bool {
        refreshBacking != .unavailable
    }

    func disconnect() {
        Log.spotify.notice("Disconnected by the person")
        refreshTask?.cancel()
        refreshTask = nil
        dropAccountState()
        // A deliberate disconnect is its own explanation; the reconnect note
        // and the last attempt's outcome are about an account that is gone.
        needsReconnect = false
        signInOutcome = nil
        signInProblem = nil
        Task { [credentials] in await credentials.clear() }
    }

    /// Everything that belongs to the account being let go, shared by a
    /// disconnect and a revoked grant. The generation bump is what every
    /// in-flight lookup and write checks after its awaits: without it, a
    /// lookup already on the wire wrote the old account's answer back into
    /// `saved` after the disconnect had cleared it.
    private func dropAccountState() {
        credentialGeneration += 1
        saved = [:]
        desiredSaved = [:]
        savedWriters = [:]
        isConnected = false
        // The refusal belonged to the account just removed. Kept, it showed
        // in Settings under the next account and hid that one's heart too.
        forgetRefusal()
    }

    /// Spotify said `invalid_grant` to a refresh: the user removed Isla at
    /// spotify.com/account/apps, or the grant died some other way. Holding on
    /// to it meant Settings said Connected forever and every track change sent
    /// one more refresh that could never succeed. The tokens go — they will
    /// never work again — and Settings asks for a reconnect.
    private func letGoOfRevokedGrant() async {
        dropAccountState()
        needsReconnect = true
        await credentials.clear()
    }

    /// One refresh at a time, shared by every caller that arrives while it is
    /// in flight.
    ///
    /// The whole body is one task, created and registered without an `await`
    /// between the check and the assignment. Reading the keychain first and
    /// registering afterwards left a suspension point in the middle, so two
    /// callers arriving together — a heart tap in the same beat as a track
    /// change — both saw no task in flight and both spent the same rotating
    /// refresh token, which invalidates the account.
    /// Internal, not private: the media controller authenticates its catalogue
    /// lookup with this, and tests prove the cached-token path through it.
    ///
    /// `rejected` is an access token the Web API has just answered 401 to.
    /// The cached token is then skipped even though its stamp says it is
    /// still good — Spotify invalidated it early, or the stamp was written by
    /// a clock that was wrong — and a refresh is spent instead. Naming the
    /// token rather than passing a bare "force" flag lets two callers that
    /// were refused together share one refresh: the second finds a different
    /// token cached by the time it asks, and uses it. Spending the rotating
    /// refresh token twice would invalidate the account.
    func freshAccessToken(rejecting rejected: String? = nil) async -> String? {
        var joined: Task<String?, Never>?
        if let existing = refreshTask {
            let token = await existing.value
            guard let rejected, token == rejected else { return token }
            joined = existing
        }
        // Joined a lookup that only read back the token that was refused. If
        // someone else started a refresh while we waited, that is the one to
        // share; checked once, not looped, because the task just awaited may
        // still be registered until its owner resumes.
        if let current = refreshTask, current != joined { return await current.value }

        let generation = credentialGeneration
        let task = Task { [weak self] () -> String? in
            guard let self else { return nil }
            let stored = await self.credentials.readTokens()
            if let expires = stored.expires,
               Date().timeIntervalSince1970 < expires,
               let token = stored.access,
               token != rejected {
                return token
            }
            guard let refresh = stored.refresh, let clientID = self.clientID else { return nil }
            let body = "grant_type=refresh_token"
                + "&refresh_token=\(Self.formEncoded(refresh))"
                + "&client_id=\(Self.formEncoded(clientID))"
            let result = await self.tokenRequest(body: body)
            // A disconnect that happened while this was in flight wins: storing
            // now would put the tokens the user just revoked back on disk, and
            // letting go of a grant would bump the generation a second time.
            guard self.credentialGeneration == generation else { return nil }
            switch result {
            case .tokens(let tokens):
                await self.store(tokens)
                return tokens.access_token
            case .invalidGrant(let detail):
                Log.spotify.error("Refresh: invalid_grant (\(SignInFailure.loggable(detail), privacy: .public)); letting the account go")
                await self.letGoOfRevokedGrant()
                return nil
            case .refused(let status, let error, _):
                Log.spotify.notice("Refresh failed: HTTP \(status, privacy: .public) \(SignInFailure.loggable(error), privacy: .public); keeping the account")
                // Offline, or Spotify having a bad minute. The account stays:
                // clearing it on any failed refresh would sign out everybody
                // whose laptop woke up before its Wi-Fi did.
                return nil
            }
        }
        refreshTask = task
        let token = await task.value
        // Only clear our own registration — a successor may already have
        // replaced it.
        if refreshTask == task { refreshTask = nil }
        return token
    }

    /// Bumped by every deliberate credential change, so an exchange that was
    /// already in flight can tell it has been overtaken.
    private var credentialGeneration = 0

    // MARK: - Liked Songs

    /// Spotify retired the per-type saved-tracks endpoints for Development
    /// Mode apps on 2026-03-09 (its February 2026 migration guide) and
    /// replaced them with `/me/library` and `/me/library/contains`, which
    /// name what they touch by URI, comma-separated, at most 40 a call. The
    /// retired paths are why the heart never worked on the built-in client.
    ///
    /// The id arrives from AppleScript, so it is checked to be a catalogue id
    /// — 22 base62 characters — before it goes anywhere near a URL. A local
    /// file or anything stranger gets no request at all.
    static func libraryURL(_ path: String, trackID: String) -> URL? {
        guard trackID.count == 22,
              trackID.unicodeScalars.allSatisfy({ $0.isASCII && CharacterSet.alphanumerics.contains($0) })
        else { return nil }
        var components = URLComponents(string: "https://api.spotify.com/v1/me/\(path)")
        components?.queryItems = [URLQueryItem(name: "uris", value: "spotify:track:\(trackID)")]
        return components?.url
    }

    /// How one authorised Web-API call ended.
    private enum Reply {
        case answered(status: Int, body: Data)
        /// The request never got an HTTP answer: offline, or dropped.
        case unreachable
        /// No usable token, or a freshly refreshed one was refused as well.
        case noToken
        /// The account changed while the call was in flight — a disconnect,
        /// or a revoked grant let go. Whatever came back belongs to an
        /// account that is gone, and must not be written anywhere.
        case overtaken
    }

    /// One Web-API call with the account's token, and the one 401 retry.
    ///
    /// A 401 is Spotify saying the access token is no good: revoked early, or
    /// the wall-clock expiry stamp was written by a wrong clock. It used to be
    /// treated like a dropped connection and retried with the same dead token
    /// until the attempts ran out. Now it buys exactly one refresh, past the
    /// cached token, and the question is asked again; a second 401 means
    /// refreshing will not help, and the call stops there.
    ///
    /// The credential generation is checked after every await, because each is
    /// a point where a disconnect can land.
    private func send(_ request: (_ token: String) -> URLRequest) async -> Reply {
        let generation = credentialGeneration
        var rejected: String?
        for _ in 0..<2 {
            let token = await freshAccessToken(rejecting: rejected)
            guard credentialGeneration == generation else { return .overtaken }
            guard let token else { return .noToken }
            tokenUnavailable = false
            let reply = try? await session.data(for: request(token))
            guard credentialGeneration == generation else { return .overtaken }
            guard let (data, response) = reply else { return .unreachable }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 401 else { return .answered(status: status, body: data) }
            rejected = token
        }
        return .noToken
    }

    private static func bearer(_ url: URL, _ token: String, method: String = "GET") -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }

    /// Returns the lookup's task so a test can wait for the answer; the
    /// heart fires and forgets. Inside a refusal's cooldown it asks nothing.
    @discardableResult
    func refreshSavedState(trackID: String, attempt: Int = 0) -> Task<Void, Never>? {
        guard isConnected, saved[trackID] == nil, mayAsk(),
              let url = Self.libraryURL("library/contains", trackID: trackID) else { return nil }
        return Task {
            switch await send({ Self.bearer(url, $0) }) {
            case .overtaken:
                return
            case .noToken:
                // No usable token. Say so, so the heart can hide instead of
                // pretending: an unliked-looking heart that does nothing when
                // pressed is worse than no heart at all.
                tokenUnavailable = true
            case .unreachable:
                // Offline or refused mid-flight. Retried, because the entry
                // stays nil and nothing else would ever ask again — the heart
                // would show hollow for a liked song for the rest of the track.
                retrySavedState(trackID: trackID, attempt: attempt)
            case .answered(let status, let data):
                if status == 403 { return refuse(data) }
                guard status == 200,
                      let flags = try? JSONDecoder().decode([Bool].self, from: data),
                      let flag = flags.first else {
                    return retrySavedState(trackID: trackID, attempt: attempt)
                }
                apiBlocked = false
                // A tap that landed while this was on the wire has already put
                // the heart where the user wants it, and its write is on the
                // way; the answer to a question asked before it is stale.
                if saved[trackID] == nil { saved[trackID] = flag }
            }
        }
    }

    private func retrySavedState(trackID: String, attempt: Int) {
        guard attempt < 3 else { return }
        // Two, four, then eight seconds.
        let delay = TimeInterval(1 << (attempt + 1))
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            // `refreshSavedState` returns its task, and a closure whose one
            // expression has a value hands that value to `assumeIsolated`:
            // Xcode 26.6 (the CI runner's) fails to compile that with "failed
            // to produce diagnostic", which Xcode 27 accepts. Dropped here.
            MainActor.assumeIsolated {
                _ = self?.refreshSavedState(trackID: trackID, attempt: attempt + 1)
            }
        }
    }

    /// Returns the track's writer, so a test can wait until Spotify agrees
    /// with the last tap; the heart fires and forgets. A tap while a write is
    /// already running joins it rather than starting a second.
    @discardableResult
    func toggleSaved(trackID: String) -> Task<Void, Never>? {
        guard isConnected, let url = Self.libraryURL("library", trackID: trackID) else { return nil }
        let before = saved[trackID] ?? false
        let wants = !before
        // Optimistic: the heart answers the tap now; a failed request puts
        // it back rather than leaving the tap looking ignored.
        saved[trackID] = wants
        desiredSaved[trackID] = wants
        if let running = savedWriters[trackID] { return running }
        let generation = credentialGeneration
        let writer = Task {
            await writeSaved(trackID: trackID, url: url, confirmed: before, generation: generation)
        }
        savedWriters[trackID] = writer
        return writer
    }

    /// Sends PUT or DELETE, one at a time, until Spotify's last answer is
    /// where the latest tap pointed — so a third tap that lands while the
    /// first PUT is in flight costs nothing, and a second sends exactly one
    /// DELETE after it. `confirmed` is the last state Spotify is known to
    /// hold, which is what the heart falls back to when a write fails.
    private func writeSaved(trackID: String, url: URL, confirmed: Bool, generation: Int) async {
        var confirmed = confirmed
        // The loop condition is re-read after every await, and nothing awaits
        // between the last check and the cleanup below, so a tap can never
        // slip in after the writer has decided to stop and be left unsent.
        while let wants = desiredSaved[trackID], wants != confirmed {
            let reply = await send { Self.bearer(url, $0, method: wants ? "PUT" : "DELETE") }
            // A disconnect has cleared `saved` and these maps already, and a
            // new account may have a writer of its own for this track by now.
            guard credentialGeneration == generation else { return }
            switch reply {
            case .answered(let status, _) where (200..<300).contains(status):
                confirmed = wants
                apiBlocked = false
                continue
            case .answered(403, let data):
                refuse(data)
            case .noToken:
                tokenUnavailable = true
            default:
                break
            }
            // Failed: the heart goes back to what Spotify last agreed to, and
            // any taps queued behind the failure are dropped with it rather
            // than retried into the same wall.
            saved[trackID] = confirmed
            break
        }
        desiredSaved[trackID] = nil
        savedWriters[trackID] = nil
    }

    // MARK: - Track identity

    /// The catalogue's exact identity for one track: ISRC plus precise duration.
    ///
    /// Decoded straight from `GET /v1/tracks/{id}`, which needs no scope
    /// beyond the library ones the account already holds. `isrc` is nil when
    /// the entry carries no `external_ids` — unknown, not absent — so callers
    /// fall back to text matching rather than treating nil as "no ISRC".
    struct TrackMetadata: Decodable, Equatable {
        let isrc: String?
        /// Milliseconds, exactly as the catalogue reports them.
        let durationMs: Int

        private enum CodingKeys: String, CodingKey {
            case durationMs = "duration_ms"
            case externalIDs = "external_ids"
        }

        private struct ExternalIDs: Decodable {
            let isrc: String?
        }

        init(isrc: String?, durationMs: Int) {
            self.isrc = isrc
            self.durationMs = durationMs
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            durationMs = try container.decode(Int.self, forKey: .durationMs)
            isrc = try container.decodeIfPresent(ExternalIDs.self, forKey: .externalIDs)?.isrc
        }
    }

    /// The catalogue's exact identity for a track, for lyric matching to join on.
    ///
    /// Gated like every other Web-API call: disconnected or blocked answers
    /// nil without touching the network, and a missing token hides the
    /// dependent features rather than raising anything. Never throws —
    /// network failure, a refused status, or an unrecognised payload all mean
    /// "unknown", and the caller falls back to title/artist matching.
    func trackMetadata(id: String) async -> TrackMetadata? {
        guard isConnected, mayAsk(),
              let url = URL(string: "https://api.spotify.com/v1/tracks/\(id)") else { return nil }
        let data: Data, status: Int
        switch await send({ Self.bearer(url, $0) }) {
        case .overtaken, .unreachable:
            return nil
        case .noToken:
            // Same contract as the saved-state lookup: without a usable
            // token the features that need the id hide rather than sit dead.
            tokenUnavailable = true
            return nil
        case .answered(let answeredStatus, let body):
            status = answeredStatus
            data = body
        }
        if status == 403 {
            refuse(data)
            return nil
        }
        guard status == 200,
              let metadata = try? JSONDecoder().decode(TrackMetadata.self, from: data) else { return nil }
        apiBlocked = false
        return metadata
    }
}

/// Serializes every keychain touch onto one actor, off the main thread.
///
/// Two reasons, and both were live bugs. Ordering: the writes used to be
/// fire-and-forget detached tasks, so a read could miss tokens that had just
/// been stored, and a disconnect's deletes could land after a reconnect's
/// writes — leaving `isConnected` true over an empty keychain, an account that
/// silently died at the next launch. Blocking: `SecItemCopyMatching` can stop
/// on the system's own ACL prompt, and an actor with one serial executor parks
/// at most one thread on that dialog instead of one per concurrent caller.
actor CredentialStore {
    private let tokens: TokenStore

    /// What the keychain last told us, kept for the life of the process.
    ///
    /// This is what stops the password prompt repeating. Every keychain read is
    /// a chance for macOS to ask — a rebuilt or re-signed app looks like a
    /// stranger to the item's ACL — and the token used to be re-read on *every
    /// track change*, because that is when the heart re-checks whether the song
    /// is saved. Locking and unlocking a Mac with music playing therefore
    /// produced prompt after prompt for the same item. Read once, remember,
    /// and the answer is given at most once per launch.
    private var cache: (expires: Double?, access: String?, refresh: String?)?
    /// Raised when the user dismissed the prompt. Asking again after somebody
    /// has said no is the behaviour being complained about; the feature simply
    /// stays off until they connect it again by hand.
    private var refused = false

    init(service: String, paths: AppPaths = .live) {
        self.tokens = TokenStore(service: service, paths: paths)
    }

    /// Where this build can actually keep credentials — see `TokenStore`.
    func backing() -> TokenStore.Backing { tokens.backing }

    /// True when an older build left an account in the login keychain. Asks
    /// for attributes only, so it cannot raise the password prompt.
    func legacyAccountExists() -> Bool { tokens.legacyAccountExists("refreshToken") }

    /// Brings that account across. This one *can* prompt, which is why it only
    /// ever runs because somebody pressed a button asking it to.
    func importLegacy() -> Bool {
        var moved: [String] = []
        for account in ["accessToken", "refreshToken", "expiresAt"] {
            guard let value = tokens.readLegacy(account),
                  tokens.write(account, value) != .unavailable else { continue }
            moved.append(account)
        }
        if !moved.isEmpty { cache = nil; refused = false }
        return Self.importSucceeded(moved: moved)
    }

    /// An import is an account only if the refresh token came across: the
    /// access token expires within the hour and the stamp means nothing alone.
    /// Any one of the three moving used to count, after which the Import row
    /// was hidden over an account that could not sign in.
    nonisolated static func importSucceeded(moved: [String]) -> Bool {
        moved.contains("refreshToken")
    }

    func read(_ account: String) -> String? {
        guard !refused else { return nil }
        return tokens.read(account)
    }

    func readTokens() -> (expires: Double?, access: String?, refresh: String?) {
        if let cache { return cache }
        guard !refused else { return (nil, nil, nil) }
        let fresh = (tokens.read("expiresAt").flatMap(Double.init),
                     tokens.read("accessToken"),
                     tokens.read("refreshToken"))
        // Nothing came back at all where something was expected: either there
        // is no account, or the prompt was dismissed. Either way, stop asking.
        if fresh.1 == nil && fresh.2 == nil {
            refused = true
            return (nil, nil, nil)
        }
        cache = fresh
        return fresh
    }

    /// Returns where the refresh token landed — the write that decides whether
    /// the account survives a relaunch — or, when Spotify sent none because it
    /// is unchanged, where the access token landed. It used to return nothing,
    /// and a write that failed everywhere was invisible.
    @discardableResult
    func storeTokens(access: String, refresh: String?, expiresAt: String) -> TokenStore.Backing {
        let accessBacking = tokens.write("accessToken", access)
        // Spotify omits the refresh token when it is unchanged; writing nil
        // over the stored one would sign the user out at the next launch.
        let refreshBacking = refresh.map { tokens.write("refreshToken", $0) }
        tokens.write("expiresAt", expiresAt)
        // Write-through, so the next read is answered from memory rather than
        // by asking the keychain — and the user — all over again.
        refused = false
        cache = (Double(expiresAt), access, refresh ?? cache?.refresh)
        return refreshBacking ?? accessBacking
    }

    func clear() {
        cache = nil
        refused = false
        tokens.delete("accessToken")
        tokens.delete("refreshToken")
        tokens.delete("expiresAt")
    }
}

private extension Data {
    func base64URLEncoded() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
