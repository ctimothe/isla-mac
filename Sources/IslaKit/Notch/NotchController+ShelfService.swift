import Foundation

/// Files put on the Shelf without a drag: the "Add to Isla Shelf" service.
extension NotchController {
    /// Keeps the files as a drop on Keep on Shelf does: placed by a person, the
    /// oldest card leaving a full Shelf, and "Added to Shelf" (or "Already on
    /// the Shelf") on the island and to VoiceOver. The panel stays as it is.
    ///
    /// Over the shield or on a dark display the cards are added and nothing is
    /// shown or said, as for a promised file that lands then
    /// (`promiseArrivalPlan`): a service call can arrive late, from an app
    /// that was slow to hand its files over, after the Mac has locked.
    func addFilesToShelf(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let plan = Self.promiseArrivalPlan(
            locked: lockPresence.isLocked || viewModel?.isLockedPresentation == true,
            asleep: screensAreAsleep
        )
        guard plan == .addAndOpen, let vm = viewModel else {
            (viewModel?.shelf ?? stores.shelf).add(urls)
            return
        }
        _ = vm.acceptDrop(urls: urls)
    }
}
