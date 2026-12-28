import Foundation
import MusicIndexFFI
import Observation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The system permission for notifications.
@MainActor
public protocol PushPermission {
    func isAllowed() async -> Bool
    /// Asks the person at the first call. After an answer, it gives that answer with no question.
    func request() async -> Bool
}

/// The values of the other models for `PushInputs` and `PushTarget`.
public struct PushSources: Equatable, Sendable {
    /// `Services.push`.
    public var base: String?
    /// False until the app reads the service list of the node. A nil `base` then does not tell that the node has no
    /// push sender (R-PUSH-9 item 10).
    public var isNodeRead: Bool
    public var showExplicit: Bool
    public var stationFeeds: [PushFeed]
    public var artistFeeds: [LibraryPushFeed]
    public var artistFeedsKnown: Bool

    public init(base: String?, isNodeRead: Bool, showExplicit: Bool, stationFeeds: [PushFeed],
                artistFeeds: [LibraryPushFeed], artistFeedsKnown: Bool) {
        self.base = base
        self.isNodeRead = isNodeRead
        self.showExplicit = showExplicit
        self.stationFeeds = stationFeeds
        self.artistFeeds = artistFeeds
        self.artistFeedsKnown = artistFeedsKnown
    }
}

/// The show of a notification that the person tapped.
public struct PushedShow: Equatable, Sendable {
    public let route: BrowserRoute
    private let id = UUID()
}

/// Runs the push choices and the push registration of musicindex-lib (musicindex ADR 0172 R-PUSH-9).
///
/// Write no event, effect, device address or message of this file in a log (R-PUSH-9 item 7). The generated types can
/// print their values, and the listener can share the playback log.
@MainActor
@Observable
public final class PushModel {
    static let choicesKey = "rainbrook.pushChoices"

    public private(set) var view: PushView
    /// The number of notified feeds above the limit of the node. The app tells the person when it is not zero.
    public private(set) var leftOut: UInt32 = 0
    /// The state `needsAddress` is not an error (R-PUSH-9 item 6).
    public private(set) var state = PushRegistrationState.off
    /// The show that the app must open. The app calls `finishShow()` after it opens the page.
    public private(set) var tappedShow: PushedShow?

    /// Gives `PushView.artistsOn` to the Library.
    @ObservationIgnored public var setLibraryArtists: (Bool) -> Void = { _ in }
    /// Runs after a bell goes off, in each location of the app, and after **Remove**. It closes the pill of that bell
    /// (musicindex ADR 0172 R-PUSH-11 item 4).
    @ObservationIgnored public var bellOff: (_ feedGuid: String) -> Void = { _ in }
    /// Asks iOS for the device token. The answer comes to `receive(deviceToken:)`.
    @ObservationIgnored public var requestToken: () -> Void = {}

    private struct StoredText { let json: String? }

    @ObservationIgnored private let choices: PushChoices
    @ObservationIgnored private var registration: PushRegistration?
    @ObservationIgnored private let platform: PushPlatform
    @ObservationIgnored private let sandbox: Bool
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let secrets: any SecretStore
    @ObservationIgnored private let http: any PushHTTP
    @ObservationIgnored private let permission: any PushPermission
    @ObservationIgnored private let nowMs: @Sendable () -> UInt64
    @ObservationIgnored private let unixSecs: @Sendable () -> Int64
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void

    @ObservationIgnored private var sources: PushSources?
    @ObservationIgnored private var isAllowed: Bool?
    @ObservationIgnored private var address: DeviceAddress?
    @ObservationIgnored private var lastTarget: PushTarget?
    @ObservationIgnored private var nodeHasPush = false
    @ObservationIgnored private var artistsOn = false
    @ObservationIgnored private var tokenRequested = false
    @ObservationIgnored private var isOpen = false
    @ObservationIgnored private var hasInputs = false
    @ObservationIgnored private var waitingShow: (feedGuid: String, title: String)?
    /// A code that came before the app read the registration from the Keychain.
    @ObservationIgnored private var waitingCode: (id: String, code: String)?
    /// The text of a `Save` that the Keychain does not have yet.
    @ObservationIgnored private var unsaved: StoredText?
    @ObservationIgnored private var opening: Task<Void, Never>?
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?

    public init(bundleID: String, sandbox: Bool, defaults: UserDefaults = .standard, secrets: any SecretStore,
                http: any PushHTTP, permission: any PushPermission,
                nowMs: @escaping @Sendable () -> UInt64 = { SearchListRunner.nowMs() },
                unixSecs: @escaping @Sendable () -> Int64 = { Int64(Date().timeIntervalSince1970) },
                sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        platform = .apple(bundleId: bundleID)
        self.sandbox = sandbox
        self.defaults = defaults
        self.secrets = secrets
        self.http = http
        self.permission = permission
        self.nowMs = nowMs
        self.unixSecs = unixSecs
        self.sleep = sleep
        let stored = defaults.string(forKey: Self.choicesKey)
        let choices = stored.flatMap { try? PushChoices.read(json: $0) } ?? PushChoices()
        self.choices = choices
        view = choices.view()
    }

    // MARK: - The app events

    /// The app opened: at the launch and each time that it comes back from the background.
    public func open() {
        guard !isOpen else { return }
        isOpen = true
        let previous = opening
        opening = Task {
            await previous?.value
            await start()
        }
    }

    /// The app went to the background.
    public func close() { isOpen = false }

    public func setSources(_ sources: PushSources) {
        guard sources != self.sources else { return }
        self.sources = sources
        refresh()
    }

    public func receive(deviceToken: Data) {
        address = .apns(token: deviceToken.map { String(format: "%02x", $0) }.joined(), sandbox: sandbox)
        refresh()
    }

    /// Reads a push that comes while the app is open. Gives true when iOS must show the notification.
    public func receive(_ payload: Data) -> Bool {
        switch pushMessage(bytes: payload) {
        case .code(let id, let code):
            if registration == nil {
                waitingCode = (id, code)
            } else {
                apply(.code(id: id, code: code, nowMs: nowMs(), unixSecs: unixSecs()))
            }
            return false
        case .live: return true
        case nil: return false
        }
    }

    /// Reads the push of a notification that the person tapped. It starts no playback (R-PUSH-1 item 5).
    public func receiveTap(_ payload: Data) {
        guard case .live(let feedGuid, _, let title, _) = pushMessage(bytes: payload) else {
            _ = receive(payload)
            return
        }
        waitingShow = (feedGuid, title)
        openShow()
    }

    public func finishShow() { tappedShow = nil }

    // MARK: - The choices

    /// Each change to on asks for the system permission first. It gives false after a refusal, and the choice stays as it
    /// was. A change to off, `removeBell` and `undoBell` need no permission.
    @discardableResult
    public func setStations(_ on: Bool) async -> Bool { await change(.setStations(on: on), on: on) }

    @discardableResult
    public func setArtists(_ on: Bool) async -> Bool { await change(.setArtists(on: on), on: on) }

    @discardableResult
    public func setBell(feedGuid: String, on: Bool, group: MediumGroup, title: String) async -> Bool {
        let accepted = await change(.setBell(feedGuid: feedGuid, on: on, group: group, title: title), on: on)
        if !on { bellOff(feedGuid) }
        return accepted
    }

    /// Clears the stored choice of the show. The two switches then control the show again.
    public func removeBell(feedGuid: String) async {
        _ = await change(.removeBell(feedGuid: feedGuid), on: false)
        bellOff(feedGuid)
    }

    /// Puts back the choice from before the last `setBell` with `on` true, for **Undo** of the bell pill.
    public func undoBell(feedGuid: String) async { _ = await change(.undoBell(feedGuid: feedGuid), on: false) }

    /// The state of the bell, or nil when the row has no bell.
    public func bell(feedGuid: String) -> Bool? {
        // `PushChoices` is not observable. Each change of a bell also changes `view`.
        _ = view
        return choices.bell(feedGuid: feedGuid)
    }

    private func change(_ event: PushEvent, on: Bool) async -> Bool {
        let allowed = on ? await permission.request() : await permission.isAllowed()
        isAllowed = allowed
        let accepted = allowed || !on
        if accepted, choices.update(event: event) { defaults.set(choices.toJson(), forKey: Self.choicesKey) }
        refresh()
        return accepted
    }

    // MARK: - The steps

    private func start() async {
        let allowed = await permission.isAllowed()
        if registration == nil { registration = await readRegistration() }
        isAllowed = allowed
        tokenRequested = false
        // `Start` can send a request immediately. Thus the crate gets the code first, and the target has the present
        // permission. With no target, the crate waits for the next one.
        lastTarget = presentTarget()
        if let code = waitingCode, registration != nil {
            waitingCode = nil
            apply(.code(id: code.id, code: code.code, nowMs: nowMs(), unixSecs: unixSecs()))
        }
        apply(.start(target: lastTarget, nowMs: nowMs(), unixSecs: unixSecs()))
    }

    /// Gives nil when the Keychain gives an error. Then the next opening of the app reads it again, because a new
    /// registration would replace the stored one.
    ///
    /// iOS keeps the Keychain item after the person deletes the app. A new installation reads it and has no notified
    /// feed, so the crate deletes the registration of the earlier installation at the node.
    private func readRegistration() async -> PushRegistration? {
        do {
            guard let json = try await secrets.read() else { return PushRegistration(platform: platform) }
            return (try? PushRegistration.read(platform: platform, json: json)) ?? PushRegistration(platform: platform)
        } catch {
            return nil
        }
    }

    private func refresh() {
        guard let target = presentTarget(), registration != nil, target != lastTarget else { return }
        lastTarget = target
        apply(.target(target: target, nowMs: nowMs(), unixSecs: unixSecs()))
    }

    /// Gives the present values to the choices. Their result is the target of the registration. It is nil while the app
    /// does not know the target.
    private func presentTarget() -> PushTarget? {
        guard let sources, let isAllowed else { return nil }
        _ = choices.update(event: .inputs(inputs: PushInputs(
            nodeHasPush: nodeHasPush, isAllowed: isAllowed, showExplicit: sources.showExplicit,
            stationFeeds: sources.stationFeeds, artistFeeds: sources.artistFeeds,
            artistFeedsKnown: sources.artistFeedsKnown)))
        hasInputs = true
        view = choices.view()
        openShow()
        if artistsOn != view.artistsOn {
            artistsOn = view.artistsOn
            setLibraryArtists(artistsOn)
        }
        if nodeHasPush, !view.notifiedFeeds.isEmpty, !tokenRequested {
            tokenRequested = true
            requestToken()
        }
        guard sources.base != nil || sources.isNodeRead else { return nil }
        return PushTarget(base: sources.base, address: address, feedGuids: view.notifiedFeeds.map(\.feedGuid),
                          feedsKnown: view.feedsKnown)
    }

    private func apply(_ event: PushRegistrationEvent) {
        guard let registration else { return }
        run(registration.update(event: event))
        let result = registration.view()
        leftOut = result.leftOut
        state = result.state
        guard result.nodeHasPush != nodeHasPush else { return }
        nodeHasPush = result.nodeHasPush
        refresh()
    }

    private func openShow() {
        guard hasInputs, let show = waitingShow else { return }
        waitingShow = nil
        // The message has no medium group. A feed that the app does not know any more opens as a release.
        tappedShow = PushedShow(route: .feed(feedGuid: show.feedGuid, title: show.title,
                                             group: choices.group(feedGuid: show.feedGuid) ?? .music))
    }

    // MARK: - The effects

    /// Runs the effects in sequence, also across events. Thus each `Save` ends before the next `Send`.
    private func run(_ effects: [PushRegistrationEffect]) {
        guard !effects.isEmpty else { return }
        let previous = work
        work = Task {
            await previous?.value
            for effect in effects { await perform(effect) }
        }
    }

    private func perform(_ effect: PushRegistrationEffect) async {
        switch effect {
        case .save(let json):
            unsaved = StoredText(json: json)
            await store()
        case .send(let request, let method, let url, let body, let bearer):
            // With no stored secret, nobody could delete the registration after a restart. Thus a request waits for
            // the next `Start` when the Keychain does not take the text. It also waits when the app is in the background,
            // because iOS would show the code push there (R-PUSH-5 item 4).
            await store()
            guard isOpen, unsaved == nil, let url = URL(string: url) else {
                apply(.networkFailed(request: request, nowMs: nowMs(), unixSecs: unixSecs()))
                return
            }
            send(request, pushRequest(method: method, url: url, body: body, bearer: bearer))
        case .wakeAt(let atMs):
            wake(at: atMs)
        }
    }

    private func store() async {
        guard let text = unsaved else { return }
        do {
            if let json = text.json { try await secrets.write(json) } else { try await secrets.delete() }
            unsaved = nil
        } catch {
            // The text stays in `unsaved`, and the next effect tries again.
        }
    }

    /// The answer does not hold the queue of the effects, because a `Save` can come while the request is open.
    private func send(_ request: UInt64, _ urlRequest: URLRequest) {
        Task {
            do {
                let answer = try await http.send(urlRequest)
                apply(.response(request: request, status: answer.status, retryAfter: answer.retryAfter,
                                body: answer.body, nowMs: nowMs(), unixSecs: unixSecs()))
            } catch {
                apply(.networkFailed(request: request, nowMs: nowMs(), unixSecs: unixSecs()))
            }
        }
    }

    private func wake(at atMs: UInt64) {
        timer?.cancel()
        timer = Task {
            // The clock of `nowMs` stops while the phone sleeps, so one wait can end too early.
            while case let now = nowMs(), now < atMs {
                do { try await sleep(.milliseconds(Int64(clamping: atMs - now))) } catch { return }
            }
            guard !Task.isCancelled else { return }
            apply(.clock(nowMs: nowMs(), unixSecs: unixSecs()))
        }
    }
}

/// Tells if the APNs token of this build is for the sandbox. The provisioning profile of a development build names the
/// environment. A build from TestFlight or from the App Store uses the production environment.
public func isPushSandbox(profile: Data?) -> Bool {
    guard let profile,
          let key = profile.range(of: Data("<key>aps-environment</key>".utf8)),
          let end = profile.range(of: Data("</string>".utf8), in: key.upperBound..<profile.endIndex) else { return false }
    return profile.range(of: Data("<string>development".utf8), in: key.upperBound..<end.upperBound) != nil
}
