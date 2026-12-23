import Foundation

/// The keyboard on surfaces with no text field. Stored properties live in NotchViewModel.swift.
extension NotchViewModel {
    /// A surface asked for by name — a hot key, a menu row, a Shortcut, a
    /// VoiceOver action — with the keyboard for somebody who needs it there.
    ///
    /// Only Clipboard and Translate used to take the keyboard, so ⌃⌥⌘I, ⌃⌥⌘L
    /// and Settings opened pages whose buttons no Tab could reach
    /// (accessibility review 2026-12-23, A2). Key, the panel is an ordinary
    /// window to AppKit: Tab, Space and the focus ring are the system's own.
    ///
    /// Only while the person navigates by keyboard (`navigatesByKeyboard`).
    /// Without that setting macOS lets Tab reach text fields and nothing else,
    /// so a key panel would offer nothing and cost everything: ⌃⌥⌘L is
    /// pressed to read along while typing in another app, and the next word
    /// typed would go to the lyrics. The surfaces that type take the keyboard
    /// either way, through `open(_:)`.
    ///
    /// The pointer's roads never come here (`land(on:)`, `turnPage(to:)`, the
    /// gear). `change` runs as a key's, so a panel that is key already goes
    /// from one surface to the next without giving the keyboard up between.
    func summon(_ change: () -> Void = {}) {
        guard navigatesByKeyboard() else { return change() }
        isTurningByKey = true
        change()
        isTurningByKey = false
        // Never over the lock: typing there is the password's.
        if !isLockedPresentation, !wantsKeyboard { wantsKeyboard = true }
    }

    /// The keyboard for a shortcut field in Settings while it records, and
    /// given back after — unless the panel had it before: a recording made on
    /// a summoned Settings would otherwise end with Tab dead on the page.
    /// A second field taking the recording over raises nothing, and the
    /// first's raise stands for both.
    func claimKeyboardForRecording(_ wants: Bool) {
        if wants {
            guard !wantsKeyboard else { return }
            wantsKeyboard = true
            recordingRaisedKeyboard = true
        } else if recordingRaisedKeyboard {
            wantsKeyboard = false
        }
    }
}
