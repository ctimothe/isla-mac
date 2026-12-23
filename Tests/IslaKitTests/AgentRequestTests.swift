import SwiftUI
import XCTest
@testable import IslaKit

/// An agent's request for input on the island (review 2026-12-23): it is
/// shown and spoken, or owed until it can be; it never costs the song or the
/// microphone their place; and the card it opens stays under a pointer and
/// leads on into the panel.
@MainActor
final class AgentRequestTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 1_000)
    private var spoken: [String] = []
    private var savedSink: ((String) -> Void)?

    override func setUp() {
        super.setUp()
        savedSink = Announcer.shared.sink
        Announcer.shared.forget()
        Announcer.shared.sink = { [unowned self] in spoken.append($0) }
    }

    override func tearDown() {
        if let savedSink { Announcer.shared.sink = savedSink }
        Announcer.shared.forget()
        super.tearDown()
    }

    private func state(
        _ phase: AgentActivityState.Phase, id: String = "1", title: String = "Claude", status: String = "",
        progress: Double? = nil, step: Int? = nil, total: Int? = nil
    ) -> AgentActivityState {
        AgentActivityState(
            id: id, title: title, status: status, phase: phase, progress: progress, step: step, total: total,
            appBundleID: nil, updatedAt: now, expiresAt: now.addingTimeInterval(600)
        )
    }

    @MainActor private struct Rig {
        let controller: NotchController
        let vm: NotchViewModel
        let stores: ProbeStores
        var agent: AgentActivityCenter { controller.stores.live.agent }
    }

    /// The controller's own hub is never started, so nothing of the Mac's is
    /// watched and no default is read; its agents are wired here as
    /// `install()` and the hub wire them.
    private func rig() throws -> Rig {
        let isolated = ProbeFixtures.isolatedStores()
        let onscreen = try XCTUnwrap(NotchGeometry.current(), "a test host always has a screen")
        let geometry = NotchGeometry(
            screen: onscreen.screen, notchSize: CGSize(width: 185, height: 38),
            notchCenterX: onscreen.screen.frame.midX, isPhysical: true
        )
        let vm = NotchViewModel(geometry: geometry, stores: isolated.stores)
        let controller = NotchController()
        controller.attachForTesting(
            viewModel: vm, rootView: NotchRootView(frame: CGRect(origin: .zero, size: geometry.windowSize))
        )
        controller.wireAgentRequests(vm)
        controller.momentsQuietForTesting = false
        controller.voiceOverIsRunning = { false }
        controller.availableUpdate = { nil }
        controller.installerState = { (.idle, nil) }
        controller.pointerLocation = { CGPoint(x: -10_000, y: -10_000) }
        controller.stores.live.agent.onNeedsAttention = { [weak controller] state in
            guard let controller else { return }
            controller.liveActivitiesChanged(controller.stores.live.agent.current.map { [.agent($0)] } ?? [])
            controller.agentNeedsAttention(state)
        }
        return Rig(controller: controller, vm: vm, stores: isolated)
    }

    private func ask(_ rig: Rig, id: String = "1", status: String = "Approve?") {
        rig.agent.apply(.start(
            id: id, title: "Claude", status: status, phase: .needsInput,
            progress: nil, step: nil, total: nil, appBundleID: nil, ttl: nil
        ))
    }

    private func spin(until done: () -> Bool = { false }, within seconds: TimeInterval = 2) {
        let deadline = Date().addingTimeInterval(seconds)
        while !done(), Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    }

    // MARK: Its place

    func testARunningAgentWaitsUnderTheSongAndTheMicrophone() {
        let recording = LiveActivity.recording(CaptureState(microphone: ["us.zoom.xos"], camera: false, muted: true))
        for phase in [AgentActivityState.Phase.running, .done, .failed] {
            let agent = LiveActivity.agent(state(phase))
            func bubble(_ live: [LiveActivity]) -> IslandActivity? {
                IslandActivity.bubbleActivity(
                    beside: .music, musicIsVisible: true, shelfCount: 2, live: live, isOpen: false, isLocked: false
                )
            }
            XCTAssertEqual(
                IslandActivity.current(
                    hud: nil, ambient: nil, isPeeking: false, musicIsVisible: true, shelfCount: 0, live: [agent]
                ),
                .music, "\(phase)"
            )
            XCTAssertEqual(bubble([agent]), .live(agent), "\(phase): beside the song, over the Shelf")
            XCTAssertEqual(bubble([agent, recording]), .live(recording), "\(phase): a muted call stays in sight")
        }
        XCTAssertEqual(
            IslandActivity.current(
                hud: nil, ambient: nil, isPeeking: true, musicIsVisible: true, shelfCount: 0,
                live: [.agent(state(.running))]
            ),
            .peek, "and new tracks are still announced"
        )
    }

    func testARequestStandsOverTheTimer() {
        let all = LiveActivity.standing(
            capture: CaptureState(microphone: ["us.zoom.xos"], camera: false),
            countdown: IslandTimerState(kind: .countdown(duration: 300), runningSince: now, banked: 0),
            stopwatch: nil, downloads: [DownloadProgress(name: "a.zip", bytesSoFar: 1, totalBytes: 2)],
            agent: state(.needsInput)
        )
        XCTAssertEqual(all.map(\.kind), ["agent", "timer", "recording", "downloads"])
        let running = LiveActivity.standing(
            capture: CaptureState(microphone: ["us.zoom.xos"], camera: false),
            countdown: IslandTimerState(kind: .countdown(duration: 300), runningSince: now, banked: 0),
            stopwatch: nil, downloads: [DownloadProgress(name: "a.zip", bytesSoFar: 1, totalBytes: 2)],
            agent: state(.running)
        )
        XCTAssertEqual(running.map(\.kind), ["timer", "recording", "agent", "downloads"])
    }

    // MARK: Its words

    func testTheLabelNamesThePhaseAndTheStep() {
        func label(_ state: AgentActivityState) -> String { LiveActivity.agent(state).accessibilityLabel(at: now) }
        XCTAssertEqual(label(state(.failed)), localized("%@, failed", "Claude"))
        XCTAssertEqual(label(state(.failed, status: "Exit 1")), localized("%@, failed: %@", "Claude", "Exit 1"))
        XCTAssertEqual(label(state(.done, step: 5, total: 5)), localized("%@, done", "Claude"))
        XCTAssertEqual(label(state(.running)), localized("%@, working", "Claude"))
        XCTAssertEqual(
            label(state(.running, status: "Testing", step: 2, total: 5)),
            "Claude, Testing, " + localized("step %d of %d", 2, 5)
        )
        XCTAssertEqual(
            label(state(.running, status: "Testing", progress: 0.4)), "Claude, Testing, " + localized("%d percent", 40)
        )
    }

    // MARK: Shown, or owed

    func testARequestOpensItsCardAndIsSpokenOnTheFreeIsland() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        ask(rig)
        XCTAssertEqual(rig.vm.expandedLive, "agent")
        XCTAssertEqual(spoken, [localized("%@, needs input: %@", "Claude", "Approve?")])
        XCTAssertTrue(rig.controller.owedAgentCards.isEmpty)
    }

    func testARequestUnderTheOpenPanelIsSpokenNowAndShownWhenItCloses() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        rig.vm.isOpen = true
        ask(rig)
        XCTAssertNil(rig.vm.expandedLive)
        XCTAssertEqual(spoken.count, 1, "a voice is heard over the panel")
        rig.vm.isOpen = false
        spin(until: { rig.vm.expandedLive != nil })
        XCTAssertEqual(rig.vm.expandedLive, "agent")
        XCTAssertEqual(spoken.count, 1, "said once")
    }

    func testARequestUnderTheLockIsSpokenAndShownAfterIt() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        rig.vm.isLockedPresentation = true
        ask(rig)
        XCTAssertNil(rig.vm.expandedLive)
        XCTAssertEqual(spoken, [])
        rig.vm.isLockedPresentation = false
        spin(until: { rig.vm.expandedLive != nil })
        XCTAssertEqual(rig.vm.expandedLive, "agent")
        XCTAssertEqual(spoken, [localized("%@, needs input: %@", "Claude", "Approve?")])
    }

    func testARequestOverFullScreenIsSpokenNowAndShownOnceItEnds() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        rig.controller.momentsQuietForTesting = true
        ask(rig)
        XCTAssertNil(rig.vm.expandedLive)
        XCTAssertEqual(spoken.count, 1)
        rig.controller.momentsQuietForTesting = false
        rig.controller.considerAgentRequest()
        spin(until: { rig.vm.expandedLive != nil })
        XCTAssertEqual(rig.vm.expandedLive, "agent")
    }

    func testARequestAnsweredWhileItWaitedIsNotRaised() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        rig.vm.isOpen = true
        ask(rig)
        rig.agent.apply(.end(id: "1"))
        rig.controller.liveActivitiesChanged([])
        rig.vm.isOpen = false
        spin(within: 0.2)
        XCTAssertNil(rig.vm.expandedLive)
        XCTAssertTrue(rig.controller.owedAgentCards.isEmpty)
    }

    /// A hand may be on its way to Pause: the request waits for the timer's
    /// card to fold.
    func testARequestDoesNotTakeAnotherCardAway() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        let timer = LiveActivity.timer(IslandTimerState(kind: .countdown(duration: 300), runningSince: Date(), banked: 0))
        rig.controller.liveActivitiesChanged([timer])
        rig.vm.expandedLive = "timer"
        rig.agent.onNeedsAttention = { [weak controller = rig.controller] state in
            controller?.liveActivitiesChanged([.agent(state), timer])
            controller?.agentNeedsAttention(state)
        }
        ask(rig)
        XCTAssertEqual(rig.vm.expandedLive, "timer")
        rig.controller.liveCardHoldEnded()
        spin(until: { rig.vm.expandedLive == "agent" })
        XCTAssertEqual(rig.vm.expandedLive, "agent", "raised once that card has folded")
    }

    func testAFinishedAgentIsHeardExceptUnderTheLock() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        rig.controller.agentFinished(state(.done))
        XCTAssertEqual(spoken, [localized("%@, done", "Claude")])
        XCTAssertNil(rig.vm.expandedLive, "a result asks for nothing")
        rig.vm.isLockedPresentation = true
        rig.controller.agentFinished(state(.done, title: "Build"))
        XCTAssertEqual(spoken.count, 1)
    }

    // MARK: The card

    func testTheCardStaysUnderThePointerAndFoldsWithoutIt() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        ask(rig)
        rig.controller.pointer.setInside(true)
        rig.controller.liveCardHoldEnded()
        XCTAssertEqual(rig.vm.expandedLive, "agent", "somebody is reading it")
        rig.controller.pointer.setInside(false)
        rig.controller.liveCardHoldEnded()
        XCTAssertNil(rig.vm.expandedLive)
        XCTAssertGreaterThan(NotchController.cardHold(voiceOver: true), NotchController.cardHold(voiceOver: false))
    }

    /// The card opens at the first click; the next, beside its buttons, goes
    /// on into the panel instead of only folding it.
    func testAClickOnAnOpenCardOpensThePanel() throws {
        let rig = try rig()
        defer { rig.stores.release() }
        let timer = LiveActivity.timer(IslandTimerState(kind: .countdown(duration: 300), runningSince: Date(), banked: 0))
        rig.controller.liveActivitiesChanged([timer])
        rig.controller.islandClicked()
        XCTAssertEqual(rig.vm.expandedLive, "timer")
        XCTAssertFalse(rig.vm.isOpen)
        rig.controller.islandClicked()
        XCTAssertTrue(rig.vm.isOpen)
        XCTAssertNil(rig.vm.expandedLive)
    }

    // MARK: The switch

    /// Agents and Scripts off: what stands is taken down at once, and nothing
    /// sent afterwards is taken.
    func testTheSwitchClearsAndRefusesAgents() throws {
        let name = "com.ctimothe.isla.agentswitch.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let hub = LiveActivityHub(environment: LiveActivityHub.Environment(
            defaults: defaults,
            makeCapture: { preconditionFailure("Recording is off by default") },
            makeDownloads: { preconditionFailure("Downloads is off by default") },
            timers: IslandTimerCenter(),
            notificationCenter: NotificationCenter(),
            holdMicrophoneMute: { false },
            releaseMicrophoneMute: {},
            onMicrophoneQueue: { _, _ in },
            onMain: { work in MainActor.assumeIsolated { work() } },
            agent: AgentActivityCenter()
        ))
        hub.start()
        defer { hub.stop() }
        let start = AgentActivityCommand.start(
            id: "1", title: "Claude", status: "", phase: .running,
            progress: nil, step: nil, total: nil, appBundleID: nil, ttl: nil
        )
        XCTAssertTrue(hub.applyAgent(start), "on by default")
        XCTAssertEqual(hub.live.map(\.kind), ["agent"])
        SettingsRowID.agents.write(false, in: defaults)
        hub.followSwitches()
        XCTAssertEqual(hub.live, [])
        XCTAssertFalse(hub.applyAgent(start))
        XCTAssertEqual(hub.live, [])
    }
}
