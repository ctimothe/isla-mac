import AppKit
import Carbon.HIToolbox
import Combine
import IOKit.ps
import SwiftUI

/// Live activities on the island. Stored properties live in NotchController.swift.
extension NotchController {
    // MARK: - Live activities (plan 2026-11-14)

    func liveActivitiesChanged(_ live: [LiveActivity]) {
        guard let vm = viewModel else { return }
        let before = (vm.activity, vm.bubble, vm.bodySize)
        vm.liveActivities = live
        // A live activity arriving or leaving moves the island and the
        // bubble: cut the clickable regions again, as the Shelf's first and
        // last file do. A timer ticking changes neither.
        if before != (vm.activity, vm.bubble, vm.bodySize) { refreshCollapsedRects() }
        // Controls whose timer has gone (cancelled, finished, reset) go too.
        if let kind = vm.expandedLive, !live.contains(where: { $0.kind == kind }) { foldTimerControls() }
        // One agent answered may leave another waiting that never had its card.
        considerAgentRequest()
    }

    /// The bubble does what a click on its activity would: the Shelf's opens
    /// the tray, the song's the player, a timer's its controls.
    func bubbleClicked() {
        guard let vm = viewModel, let bubble = vm.bubble else { return }
        switch bubble {
        case .shelf: islandClicked(opening: .tray)
        case .music, .peek: islandClicked(opening: .player)
        case .live(let live): liveClicked(live)
        default: islandClicked()
        }
    }

    func liveClicked(_ live: LiveActivity) {
        if live.hasControls {
            // A timer's Pause and Cancel, the microphone's Mute and Quit: a
            // card in place, as the iPhone's long-press opens one. From the
            // bubble it takes the island until it folds (`IslandActivity.current`).
            guard let vm = viewModel else { return }
            if vm.expandedLive == live.kind {
                // The card is open: a click beside its buttons goes on into
                // the panel. It only folded the card until 2026-12-23, so for
                // the length of a timer no click opened Isla at all, and the
                // click is the one door the app teaches. The panel first,
                // while the island is still the size that was clicked.
                islandClicked(opening: vm.openTarget)
                foldTimerControls()
            } else {
                withAnimation(Theme.island(reduceMotion: SystemAppearance.shared.reduceMotion)) {
                    vm.expandedLive = live.kind
                }
                refreshCollapsedRects()
                scheduleTimerControlsFold()
            }
            return
        }
        switch live {
        case .timer, .stopwatch, .agent:
            break
        case .recording:
            // A camera alone names no app and has nothing to mute; its click
            // opens the panel, as the island's does (`NotchViewModel.click`).
            islandClicked(opening: viewModel?.openTarget)
        case .downloads:
            // Finder, on purpose: the folder is what the ring is about, a
            // click on the finished download goes there too, and the panel
            // has nothing to say about a download.
            if let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first {
                NSWorkspace.shared.open(folder)
            }
        }
    }

    /// The controls fold on their own 6 s after they opened or were last
    /// pressed, as an alert's hold does; a press restarts the wait. Longer
    /// under VoiceOver (`cardHold`), and never under the pointer.
    private func scheduleTimerControlsFold(after delay: TimeInterval? = nil) {
        timerControlsFold?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.liveCardHoldEnded() }
        timerControlsFold = work
        // Read at each hold, not once at launch: VoiceOver is toggled with
        // ⌘F5 mid-session as often as not.
        let hold = delay ?? Self.cardHold(voiceOver: voiceOverIsRunning())
        DispatchQueue.main.asyncAfter(deadline: .now() + hold, execute: work)
    }

    /// 6 s is enough to move a pointer onto a button. Under VoiceOver the card
    /// is heard first and the cursor then walked to it, so it gets the same
    /// stretch an armed confirmation does (3 s to 8 s,
    /// `ArmedConfirmations.armedDuration`).
    nonisolated static func cardHold(voiceOver: Bool) -> TimeInterval {
        voiceOver ? 16 : 6
    }

    /// The hold is over. A pointer resting on the card is somebody reading it
    /// or reaching for a button, so it waits a second at a time until they
    /// have gone, as every alert does (`ambientRecheck`). A card an alert
    /// covers has not been seen: its hold starts again.
    func liveCardHoldEnded() {
        timerControlsFold = nil
        guard let vm = viewModel, vm.expandedLive != nil else { return }
        if !vm.isOpen {
            if vm.activity.isAlert {
                scheduleTimerControlsFold()
                return
            }
            if let wait = Self.ambientRecheck(pointerInside: pointer.isInside) {
                scheduleTimerControlsFold(after: wait)
                return
            }
        }
        foldTimerControls()
    }

    private func foldTimerControls() {
        timerControlsFold?.cancel()
        timerControlsFold = nil
        guard let vm = viewModel, vm.expandedLive != nil else { return }
        withAnimation(Theme.island(reduceMotion: SystemAppearance.shared.reduceMotion)) { vm.expandedLive = nil }
        refreshCollapsedRects()
        // A request may have been waiting for this card to go.
        considerAgentRequest()
    }

    func timerControl(_ control: TimerControl) {
        guard let vm = viewModel, let kind = vm.expandedLive else { return }
        let timers = stores.live.timers
        switch (kind, control) {
        case ("timer", .pause): timers.pauseCountdown()
        case ("timer", .resume): timers.resumeCountdown()
        case ("timer", .cancel), ("timer", .reset): timers.cancelCountdown()
        case ("stopwatch", .pause): timers.pauseStopwatch()
        case ("stopwatch", .resume): timers.resumeStopwatch()
        case ("stopwatch", .reset), ("stopwatch", .cancel): timers.resetStopwatch()
        default: break
        }
        scheduleTimerControlsFold()
    }

    func microphoneControl(_ control: MicrophoneControl) {
        guard let vm = viewModel, case .live(.recording(let state)) = vm.activity else { return }
        switch control {
        case .mute: stores.live.setMicrophoneMuted(true)
        case .unmute: stores.live.setMicrophoneMuted(false)
        case .show(let app):
            NSRunningApplication.runningApplications(withBundleIdentifier: app).first?.activate()
            foldTimerControls()
            return
        case .quit:
            // Which app, chosen from a menu naming each: the row is the
            // confirmation. `terminate` is the app's own Quit, so one with
            // unsaved work asks about it as ⌘Q would.
            var seen = Set<String>()
            let apps = state.microphoneApps.map(LiveActivityHub.owningApp(of:)).filter { seen.insert($0).inserted }
            let rows: [(title: String, run: () -> Void)] = apps.map { app in
                let name = MicrophoneControlsView.name(of: app)
                return (localized("Quit %@", name), { [weak self] in
                    NSRunningApplication.runningApplications(withBundleIdentifier: app).forEach { $0.terminate() }
                    self?.foldTimerControls()
                })
            }
            guard !rows.isEmpty, let rootView, let window = rootView.window else { return }
            // The card stays while the menu tracks, so the choice has a card
            // to come back to; the hold starts again below once it closes.
            timerControlsFold?.cancel()
            let point = rootView.convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
            IslandMenu.choices(rows).popUp(positioning: nil, at: point, in: rootView)
        }
        scheduleTimerControlsFold()
    }

    func agentControl(_ control: AgentControl) {
        switch control {
        case .openApp(let bundleID):
            let owner = LiveActivityHub.owningApp(of: bundleID)
            if let running = NSRunningApplication.runningApplications(withBundleIdentifier: owner).first {
                running.activate()
            } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: owner) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
            // A failure stands until somebody has seen to it, and going to the
            // app it failed in is that.
            if let shown = stores.live.agent.current, shown.phase == .failed {
                stores.live.agent.dismiss(id: shown.id)
            }
            foldTimerControls()
        case .dismiss:
            stores.live.agent.dismiss()
            foldTimerControls()
        }
    }

    /// Handles `isla://agent?...` URLs opened from shell hooks or scripts.
    @discardableResult
    func handleAgentURL(_ url: URL) -> Bool {
        guard let command = AgentActivityCommand.parse(url) else { return false }
        applyAgentCommand(command)
        return true
    }

    /// False when Agents and Scripts is off and the command was not taken.
    @discardableResult
    func applyAgentCommand(_ command: AgentActivityCommand) -> Bool {
        stores.live.applyAgent(command)
    }

    // MARK: An agent's request

    /// An agent entered `.needsInput` or `.failed`, or asks something new
    /// while it waits: its card opens on the shut island, and VoiceOver hears
    /// it.
    ///
    /// Everything that keeps the card off the island used to drop the request
    /// for good, words and all, and a full-screen terminal or the open player
    /// is where the person usually is. Now the two are apart. The words need
    /// only an unlocked Mac. The card is owed until the island is free, as
    /// Battery Low's alert is. No haptic: the trackpad answers what a hand
    /// did, and no hand did this.
    func agentNeedsAttention(_ state: AgentActivityState) {
        owedAgentCards.insert(state.id)
        if agentWordsCanBeHeard {
            owedAgentWords.remove(state.id)
            Announcer.shared.announce(LiveActivity.agent(state).accessibilityLabel(at: Date()))
        } else {
            owedAgentWords.insert(state.id)
        }
        raiseOwedAgentRequest()
    }

    /// An agent finished. Heard, because its green mark is gone in seconds;
    /// not owed afterwards, because nothing waits on it.
    func agentFinished(_ state: AgentActivityState) {
        guard agentWordsCanBeHeard else { return }
        Announcer.shared.announce(LiveActivity.agent(state).accessibilityLabel(at: Date()))
    }

    private var agentScreenIsLocked: Bool {
        lockPresence.isLocked || viewModel?.isLockedPresentation == true
    }

    /// Unlocked, with this user at the Mac. Not the open panel, a full-screen
    /// app or a drag: those hide a card, and a voice is heard over them.
    private var agentWordsCanBeHeard: Bool { !agentScreenIsLocked && sessionActive }

    /// Something that held a request back may have ended. A pass later:
    /// `@Published` announces before it stores, and the rule reads the stored
    /// values.
    func considerAgentRequest() {
        guard !owedAgentCards.isEmpty || !owedAgentWords.isEmpty else { return }
        DispatchQueue.main.async { [weak self] in self?.raiseOwedAgentRequest() }
    }

    /// Speaks and shows what is owed, as far as the moment allows. The one
    /// place the rule lives, so every path back to a free island comes here.
    func raiseOwedAgentRequest() {
        agentRequestRetry?.cancel()
        agentRequestRetry = nil
        // Answered, dismissed or expired while it waited: nothing is owed.
        let waiting = stores.live.agent.sessions.filter(\.needsAttention)
        let ids = Set(waiting.map(\.id))
        owedAgentCards.formIntersection(ids)
        owedAgentWords.formIntersection(ids)

        if !owedAgentWords.isEmpty, agentWordsCanBeHeard {
            // One sentence for all of them: each announcement interrupts the
            // one before it.
            let words = waiting.filter { owedAgentWords.contains($0.id) }
                .map { LiveActivity.agent($0).accessibilityLabel(at: Date()) }
            owedAgentWords.removeAll()
            Announcer.shared.announce(words.joined(separator: ". "))
        }

        // The card draws the highest agent alone. One owed behind it waits
        // for it to be answered (`liveActivitiesChanged`).
        guard let vm = viewModel, let current = stores.live.agent.current, owedAgentCards.contains(current.id),
              vm.liveActivities.contains(where: { $0.kind == "agent" }) else { return }
        // Nobody would see it, or an alert holds the island: each of these
        // asks again as it ends.
        guard !Self.alertsBlocked(isOpen: vm.isOpen, isDropTargeted: vm.isDropTargeted, isLocked: agentScreenIsLocked),
              !screensAreAsleep, !screenSaverRunning, sessionActive, !vm.activity.isAlert else { return }
        // Another activity's card is open, perhaps with a hand on its way to
        // Pause; it folds in seconds.
        guard vm.expandedLive == nil || vm.expandedLive == "agent" else { return }
        guard !momentsAreQuiet() else {
            let work = DispatchWorkItem { [weak self] in self?.raiseOwedAgentRequest() }
            agentRequestRetry = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.agentRequestRetryDelay, execute: work)
            return
        }
        owedAgentCards.remove(current.id)
        withAnimation(Theme.island(reduceMotion: SystemAppearance.shared.reduceMotion)) {
            vm.expandedLive = "agent"
        }
        refreshCollapsedRects()
        scheduleTimerControlsFold()
    }

    /// How soon a request held back by full screen alone is tried again. The
    /// Space change usually asks sooner; this is for a quiet that ends without
    /// one (a mirror unplugged, a player giving the menu bar back), and runs
    /// only while a request is owed.
    static let agentRequestRetryDelay: TimeInterval = 15

    /// Everything on the island that can hold a request back, heard as it
    /// goes: the panel, a drag, the lock, and each alert.
    func wireAgentRequests(_ vm: NotchViewModel) {
        let changes: [AnyPublisher<Void, Never>] = [
            vm.$isOpen.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            vm.$isDropTargeted.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            vm.$isLockedPresentation.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            vm.$isPeeking.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            vm.$hudShown.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            vm.$confirmation.map { $0 == nil }.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            vm.$ambient.map { $0 == nil }.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
            vm.$updateOffer.map { $0 == nil }.removeDuplicates().map { _ in () }.eraseToAnyPublisher(),
        ]
        Publishers.MergeMany(changes)
            .sink { [weak self] in
                MainActor.assumeIsolated { self?.considerAgentRequest() }
            }
            .store(in: &cancellables)
    }

    func timerFinished(_ duration: TimeInterval) {
        foldTimerControls()
        // Heard whether or not the island can draw the alert: a timer that
        // ends behind a full-screen film still rang.
        NSSound(named: "Glass")?.play()
        presentAmbient(.timerDone(duration: duration))
    }

    /// Selects a file in ~/Downloads in Finder. A file already moved or
    /// deleted opens the folder instead, rather than nothing.
    static func revealDownload(named name: String) {
        guard let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else { return }
        let file = folder.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: file.path) {
            NSWorkspace.shared.activateFileViewerSelecting([file])
        } else {
            NSWorkspace.shared.open(folder)
        }
    }

    func downloadEvent(_ event: DownloadEvent) {
        switch event {
        case .finished(let url): viewModel?.confirm(.downloaded(name: url.lastPathComponent))
        case .airDropReceived(let url): viewModel?.confirm(.airDropped(name: url.lastPathComponent))
        }
    }
}
