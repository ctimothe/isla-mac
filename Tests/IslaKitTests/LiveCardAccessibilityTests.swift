import AppKit
import SwiftUI
import XCTest
@testable import IslaKit

/// A live activity's card on the shut island, and the menu's timer rows, as an
/// assistive client finds them (accessibility review 2026-12-23, A1 and A3).
///
/// The card's Pause, Mute and Dismiss were drawn inside an element that ignored
/// its children, so VoiceOver found one "Isla" button that said it opens the
/// panel; and a timer could be started only from a menu that needs a
/// right-click.
@MainActor
final class LiveCardAccessibilityTests: XCTestCase {
    private let countdown = IslandTimerState(kind: .countdown(duration: 300), runningSince: Date(), banked: 0)
    private let stopwatch = IslandTimerState(kind: .stopwatch, runningSince: Date(), banked: 0)

    private var agent: AgentActivityState {
        AgentActivityState(
            id: AgentActivityState.defaultID, title: "Claude", status: "Allow the command?", phase: .needsInput,
            progress: nil, step: nil, total: nil, appBundleID: nil, updatedAt: Date(), expiresAt: Date() + 600
        )
    }

    private func read(
        _ live: [LiveActivity], expanded: String? = nil, locked: Bool = false, _ wire: (NotchViewModel) -> Void = { _ in }
    ) async throws -> AXNode {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        let vm = NotchViewModel(geometry: try LabGeometry.make(physical: true), stores: isolated.stores)
        vm.liveActivities = live
        vm.expandedLive = expanded
        vm.isLockedPresentation = locked
        wire(vm)
        let size = CGSize(width: VisualLab.windowSize.width, height: vm.geometry.windowSize.height)
        let root = await AXProbe.tree(of: NotchContentView(vm: vm), size: size)
        XCTAssertEqual(AccessibilitySweepTests.unnamedControls(in: root).count, 0, root.dump)
        return root
    }

    private func press(_ title: String, in root: AXNode) throws {
        let button = try XCTUnwrap(root.all(role: "AXButton").first { $0.label == title }, "no \(title)\n\(root.dump)")
        XCTAssertTrue(button.press(), root.dump)
    }

    private func island(in root: AXNode) throws -> AXNode {
        try XCTUnwrap(
            root.all { $0.role == "AXButton" && $0.label == ProductIdentity.displayName }.first, root.dump
        )
    }

    // MARK: - The cards

    func testATimersCardOffersPauseAndCancel() async throws {
        var controls: [TimerControl] = []
        var clicks = 0
        let root = try await read([.timer(countdown)], expanded: "timer") {
            $0.onTimerControl = { controls.append($0) }
            $0.onIslandClick = { clicks += 1 }
        }
        try press(localized("Pause"), in: root)
        try press(localized("Cancel Timer"), in: root)
        XCTAssertEqual(controls, [.pause, .cancel])

        XCTAssertTrue(
            root.all { $0.role == "AXButton" && $0.label == ProductIdentity.displayName }.isEmpty,
            "the card's container is named by the timer, not a button over its buttons\n\(root.dump)"
        )
        XCTAssertEqual(clicks, 0)
        XCTAssertFalse(root.perform(named: "Hide the Controls"), "a press opens the panel now; nothing folds the card by name")
    }

    func testAStopwatchsCardOffersPauseAndReset() async throws {
        var controls: [TimerControl] = []
        let root = try await read([.stopwatch(stopwatch)], expanded: "stopwatch") {
            $0.onTimerControl = { controls.append($0) }
        }
        try press(localized("Pause"), in: root)
        try press(localized("Reset Stopwatch"), in: root)
        XCTAssertEqual(controls, [.pause, .reset])
    }

    func testTheMicrophonesCardOffersMuteAndQuit() async throws {
        var controls: [MicrophoneControl] = []
        // An app no Mac has: its name falls back to the id, and nothing real
        // is looked up or brought forward.
        let app = "com.example.isla-no-such-app"
        let state = CaptureState(microphoneApps: [app], cameraInUse: false)
        let root = try await read([.recording(state)], expanded: "recording") {
            $0.onMicrophoneControl = { controls.append($0) }
        }
        try press(localized("Mute Microphone"), in: root)
        let owner = MicrophoneControlsView.name(of: LiveActivityHub.owningApp(of: app))
        try press(localized("Quit %@…", owner), in: root)
        XCTAssertEqual(controls, [.mute, .quit])
    }

    func testAnAgentsCardOffersDismiss() async throws {
        var controls: [AgentControl] = []
        let root = try await read([.agent(agent)], expanded: "agent") {
            $0.onAgentControl = { controls.append($0) }
        }
        try press(localized("Dismiss"), in: root)
        XCTAssertEqual(controls, [.dismiss])
    }

    // MARK: - The hint

    func testAPressIsDescribedByWhatItDoes() async throws {
        let resting = try island(in: try await read([]))
        XCTAssertEqual(resting.help, localized("Opens the panel"))
        let compact = try island(in: try await read([.timer(countdown)]))
        XCTAssertEqual(compact.help, localized("Shows the controls"), "a timer answers with its card, not the panel")
    }

    // MARK: - The menu's timer rows

    func testTheRestingIslandStartsATimerAndAStopwatch() async throws {
        var kinds: [IslandMenuItem.Kind] = []
        let root = try await read([]) { $0.onIslandMenuAction = { kinds.append($0) } }
        let offered = Set(try island(in: root).customActions)
        let expected = IslandTimerCenter.presetMinutes.map { localized("Start %d min Timer", $0) }
            + [localized("Start Stopwatch")]
        XCTAssertEqual(offered, Set(expected), root.dump)
        XCTAssertTrue(root.perform(named: localized("Start %d min Timer", 5)), root.dump)
        XCTAssertTrue(root.perform(named: localized("Start Stopwatch")), root.dump)
        XCTAssertEqual(kinds, [.startTimer(minutes: 5), .startStopwatch])
    }

    /// The locked island opens no menu, so it offers none of its rows.
    func testTheLockedIslandOffersNoRows() async throws {
        let root = try await read([], locked: true)
        XCTAssertEqual(try island(in: root).customActions, [], root.dump)
    }

    /// Whatever holds the island, the timer standing behind it can be paused
    /// or cancelled, and a running stopwatch is not offered a second start.
    func testTheRowsFollowWhatRuns() {
        var paused = countdown
        paused.runningSince = nil
        let kinds = IslandMenu.accessibilityRows(live: [.agent(agent), .timer(paused), .stopwatch(stopwatch)]).map(\.kind)
        XCTAssertEqual(Array(kinds.prefix(4)), [.resumeTimer, .cancelTimer, .pauseStopwatch, .resetStopwatch])
        XCTAssertFalse(kinds.contains(.startStopwatch))
        XCTAssertFalse(kinds.contains(.separator))
        XCTAssertTrue(kinds.contains(.startTimer(minutes: 25)))
        let titles = IslandMenu.accessibilityRows(live: [.timer(paused), .stopwatch(stopwatch)]).map(\.title)
        XCTAssertEqual(Set(titles).count, titles.count, "the rotor tells its rows apart by name")
    }
}
