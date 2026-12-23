import CoreGraphics
import Foundation

/// The six sections of Settings, in the order the sidebar lists them (design
/// target, 2026-12-10; the ten of redesign 2026-10-15 folded together, spec §10).
///
/// General takes the shortcuts; Music takes the lyrics and the connections;
/// Tools holds the three pages that are not music (Clipboard, Translate,
/// Screenshots); Privacy keeps what hides Isla's contents from other eyes.
///
/// Pure data: the sidebar, the form, the deep links and "the last section shown"
/// all read this one enum, so a section cannot be in the sidebar and missing
/// from the table, or the other way round. `SettingsTableTests` holds the
/// order, the titles and the icons.
enum SettingsSection: String, CaseIterable, Identifiable {
    case general, music, lockScreen, tools, privacy, about

    var id: String { rawValue }

    /// The section last shown, restored on the next open (HIG: a settings window
    /// opens where it was left). Not in the per-tier env files or anywhere a
    /// reviewer must look: one string, the case's raw value.
    static let storageKey = "settings.lastSection"
    static let `default`: SettingsSection = .general

    /// What a suite remembers, or General when nothing is stored — or when what
    /// is stored is a section this build does not have, which a downgrade or a
    /// hand-written default can leave.
    ///
    /// Four of the ten earlier sections no longer exist; each one opens where
    /// its rows went, so a Mac last left on Lyrics does not fall back to General
    /// and look for them there.
    static func stored(in defaults: UserDefaults) -> SettingsSection {
        guard let stored = defaults.string(forKey: storageKey) else { return .default }
        return SettingsSection(rawValue: stored) ?? moved[stored] ?? .default
    }

    /// Where the rows of a section that was folded away now live. "spotify" is
    /// the section Connections replaced on 2026-10-25, and Connections is now
    /// part of Music.
    private static let moved: [String: SettingsSection] = [
        "shortcuts": .general,
        "lyrics": .music, "connections": .music, "spotify": .music,
        "translate": .tools, "screenshots": .tools,
    ]

    func store(in defaults: UserDefaults) {
        defaults.set(rawValue, forKey: Self.storageKey)
    }

    /// The sidebar's label and the heading of the form's first group. Written
    /// as literals inside `localized(...)` so `test-localizations.sh` sees each
    /// one used.
    var title: String {
        switch self {
        case .general: return localized("General")
        case .music: return localized("Music")
        case .lockScreen: return localized("Lock Screen")
        case .tools: return localized("Tools")
        case .privacy: return localized("Privacy")
        case .about: return localized("About")
        }
    }

    /// What the tile at the head of the row draws: a white glyph on a neutral
    /// tile, the same for all six, so the only colour in the sidebar is the
    /// selected row in the system accent (design target; the ten sections
    /// before it drew System Settings' own coloured pane icons). Tools wears
    /// Translate's glyph, the one page of the three that has no other home.
    var glyph: IslandGlyph {
        switch self {
        case .general: return .gearFilled
        case .music: return .music
        case .lockScreen: return .lock
        case .tools: return .translate
        case .privacy: return .eyeSlash
        case .about: return .info
        }
    }
}

/// What a row holds when nothing is stored (spec §10's brackets, §14).
enum SettingsDefault: Equatable {
    case on
    case off
    case number(Double)
    case text(String)

    var isOn: Bool? {
        switch self {
        case .on: return true
        case .off: return false
        case .number, .text: return nil
        }
    }
}

/// Every control the form can draw, by identity.
///
/// A row is one identity whatever it draws: `rows(in:)` on a section's blocks is
/// the list a test reads, and the view dispatches on it. A row that is one
/// stored value names its `key` and its `defaultValue` here and nowhere else —
/// `NotchViewModel`'s accessors read the default back from this table, so
/// "absent means the spec's default" cannot drift between the form and the code
/// that obeys it.
@MainActor
enum SettingsRowID: String, CaseIterable, Hashable {
    // General
    case launchAtLogin, openLoginItems, openOnHover, hoverDelay, swipeToOpen, panelWidth
    case charging, headphones, newTracks, volumeAndBrightness, accessibilityPermission
    // The Island Shows, added 2026-11-14 (plan `2026-11-14-islandcn-activities`)
    case lowBattery, lowPowerFromAlert, fullBattery, recording, downloads
    case agents, quietInFullScreen
    // Tools: Clipboard
    case clipboardHistory, includeImages, keepPinned
    // Privacy
    case coverClipboard, coverTranslate, hideFromRecording
    // General: Keyboard Shortcuts
    case shortcutOpenPanel, shortcutClipboard, shortcutLyrics, shortcutTranslate, restoreShortcuts
    // Music
    case nowPlayingReader, automationStatus, automationPermission
    case musicOnly, installedPlayers, volumeAndOutput, lyricBand
    // Music: Lyrics
    case showLyrics, wordKaraoke, showNextLineEarly, lyricDelay, resetLyricDelay
    case translateLyrics, translateTo, lookUpLyricsOnline
    case openLyricsFolder, addLyricsFolder, importLRC, rescanLocalLyrics
    case clearImportedLyrics, clearBindings, libraryFolders, unassignedCorrections
    // Lock Screen
    case showOnLockScreen, cardStyle, restAsBanner, cardSize
    // Tools: Translate
    case translateOnline, keepHistory, speakButton, translationLanguages
    // Music: Connections
    case appleMusicConnection, spotifyConnection, spotifyImport, otherConnections
    // Tools: Screenshots
    case saveClipboardScreenshots, showScreenCaptures, showScreenshotsFolder, clearScreenshotsFolder
    // About
    case aboutHead, updatePanel, updateStatus, updateNow, updateMoreInfo, updateCancel, updateRetry, updateQuit, downloadUpdate
    case checkForUpdatesAutomatically
    case copyDiagnostics, reportProblem, acknowledgements, quit

    /// What kind of control the row is. The view's dispatch and a test's "this
    /// is a switch, so it has a default" both read it.
    enum Kind: Equatable {
        case toggle, slider, choice, popUp, shortcut
        /// A push button on a trailing row (spec §10: never a red text row).
        case push
        /// A plain tappable row with a glyph, the way a list row in System
        /// Settings is: Copy Diagnostics and its neighbours.
        case link
        /// A label and a value, read and not set.
        case value
        /// Drawn by a view of its own: the lyric-delay controls, the style
        /// previews, the Spotify and About heads, the folder list.
        case custom
    }

    var kind: Kind {
        switch self {
        case .launchAtLogin, .openOnHover, .swipeToOpen, .quietInFullScreen, .charging, .headphones, .newTracks, .volumeAndBrightness,
             .lowBattery, .lowPowerFromAlert, .fullBattery, .recording, .downloads, .agents,
             .clipboardHistory, .includeImages, .keepPinned, .coverClipboard, .coverTranslate, .hideFromRecording,
             .musicOnly, .volumeAndOutput, .lyricBand, .showLyrics, .wordKaraoke, .translateLyrics,
             .lookUpLyricsOnline, .showOnLockScreen, .restAsBanner, .translateOnline, .keepHistory, .speakButton,
             .saveClipboardScreenshots, .showScreenCaptures, .checkForUpdatesAutomatically:
            return .toggle
        case .hoverDelay, .panelWidth:
            return .slider
        case .showNextLineEarly, .cardSize:
            return .choice
        case .translateTo:
            return .popUp
        case .shortcutOpenPanel, .shortcutClipboard, .shortcutLyrics, .shortcutTranslate:
            return .shortcut
        case .openLoginItems, .restoreShortcuts, .nowPlayingReader, .automationPermission, .accessibilityPermission,
             .resetLyricDelay,
             .openLyricsFolder, .addLyricsFolder, .importLRC, .rescanLocalLyrics, .clearImportedLyrics,
             .clearBindings, .translationLanguages, .spotifyImport, .showScreenshotsFolder,
             .clearScreenshotsFolder, .updateStatus, .updateNow, .updateMoreInfo, .updateCancel, .updateRetry,
             .updateQuit, .downloadUpdate, .quit:
            return .push
        case .copyDiagnostics, .reportProblem, .acknowledgements:
            return .link
        case .automationStatus:
            return .value
        case .lyricDelay, .cardStyle, .libraryFolders, .unassignedCorrections, .installedPlayers, .aboutHead,
             .updatePanel, .appleMusicConnection, .spotifyConnection, .otherConnections:
            return .custom
        }
    }

    /// The row's label (or, for a push row, its button). The lock-style row's
    /// title is the group header over its previews, but it is also the name the
    /// radio group of previews carries.
    var title: String {
        switch self {
        case .launchAtLogin: return localized("Launch at Login")
        case .openLoginItems: return localized("Open Login Items…")
        case .openOnHover: return localized("Open on Hover")
        case .hoverDelay: return localized("Hover Delay")
        case .swipeToOpen: return localized("Swipe to Open and Close")
        case .quietInFullScreen: return localized("Quiet in Full Screen")
        case .panelWidth: return localized("Panel Width")
        // Not "Charging": that is the island's word since spec §19.14
        // («Зарядка»), and the row's Russian was an accusative («Зарядку»)
        // no status line could use. One key cannot be both.
        case .charging: return localized("Charger Connected")
        case .headphones: return localized("Headphones Connecting")
        case .newTracks: return localized("New Tracks")
        case .lowBattery: return localized("Low Battery Alert")
        case .lowPowerFromAlert: return localized("Click Alert for Low Power Mode")
        case .fullBattery: return localized("Fully Charged")
        case .recording: return localized("Microphone and Camera")
        case .downloads: return localized("Downloads")
        case .agents: return localized("Agents and Scripts")
        case .volumeAndBrightness: return localized("Volume and Brightness")
        case .accessibilityPermission: return localized("Accessibility")
        case .clipboardHistory: return localized("Clipboard History")
        case .includeImages: return localized("Include Images")
        case .keepPinned: return localized("Keep Pinned Items")
        case .coverClipboard: return PrivacyMode.Section.clipboard.settingsTitle
        case .coverTranslate: return PrivacyMode.Section.translate.settingsTitle
        case .hideFromRecording: return localized("Hide from Screen Recording")
        case .shortcutOpenPanel: return HotKeyAction.openPanel.title
        case .shortcutClipboard: return HotKeyAction.showClipboard.title
        case .shortcutLyrics: return HotKeyAction.showLyrics.title
        case .shortcutTranslate: return HotKeyAction.translateClipboard.title
        case .restoreShortcuts: return localized("Restore Default Shortcuts")
        case .nowPlayingReader: return localized("Now Playing reader")
        case .automationStatus: return localized("Automation")
        case .automationPermission: return localized("Permission")
        case .musicOnly: return localized("Music Only")
        // The group's header, and what VoiceOver calls the list of players.
        case .installedPlayers: return localized("Players on This Mac")
        case .volumeAndOutput: return localized("Output Button")
        case .lyricBand: return localized("Lyric Band")
        case .showLyrics: return localized("Show Lyrics")
        case .wordKaraoke: return localized("Word Karaoke")
        case .showNextLineEarly: return localized("Show Next Line Early")
        case .lyricDelay: return localized("Lyric Delay")
        case .resetLyricDelay: return localized("Reset Lyric Delay")
        case .translateLyrics: return localized("Translate Lyrics")
        case .translateTo: return localized("Translate To")
        case .lookUpLyricsOnline: return localized("Look Up Lyrics Online")
        case .openLyricsFolder: return localized("Open Lyrics Folder")
        case .addLyricsFolder: return localized("Add Lyrics Folder…")
        case .importLRC: return localized("Import LRC…")
        case .rescanLocalLyrics: return localized("Rescan Local Lyrics")
        case .clearImportedLyrics: return localized("Clear Imported Lyrics")
        // The ellipsis is the difference between the button and its own question
        // ("Reset Matches and Timing", armed): with the same words in both, the
        // first press would look and sound as if it had done nothing.
        case .clearBindings: return localized("Reset Matches and Timing…")
        case .libraryFolders: return localized("Local Lyrics Library")
        case .unassignedCorrections: return localized("Timing Without a Song")
        case .showOnLockScreen: return localized("Show on Lock Screen")
        case .cardStyle: return localized("Card Style")
        case .restAsBanner: return localized("Rest as Banner")
        case .cardSize: return localized("Card Size")
        case .translateOnline: return localized("Translate Online")
        case .keepHistory: return localized("Keep History")
        case .speakButton: return localized("Speak Button")
        case .translationLanguages: return localized("Translation Languages…")
        case .appleMusicConnection: return PlayerApp.music.displayName
        case .spotifyConnection: return PlayerApp.spotify.displayName
        case .spotifyImport: return localized("From another Mac")
        // What VoiceOver calls the list of the other services.
        case .otherConnections: return localized("Other Services")
        case .saveClipboardScreenshots: return localized("Save Clipboard Screenshots")
        case .showScreenCaptures: return localized("Show Screen Captures")
        case .showScreenshotsFolder: return localized("Show Screenshots Folder")
        case .clearScreenshotsFolder: return localized("Clear Screenshots Folder")
        case .aboutHead: return localized("About %@", ProductIdentity.displayName)
        // What the update card says is `UpdatePresentation`'s; this is only the
        // name of the card for an assistive client and the table's tests.
        case .updatePanel: return localized("Software Update")
        case .updateStatus: return localized("Check for Updates")
        case .updateNow: return localized("Update Now")
        case .updateMoreInfo: return localized("More Info…")
        case .updateCancel: return localized("Cancel")
        case .updateRetry: return localized("Try Again")
        case .updateQuit: return localized("Quit Isla")
        // The version is the update's, known only to the view that draws it.
        case .downloadUpdate: return localized("Download Isla %@", "").trimmingCharacters(in: .whitespaces)
        case .checkForUpdatesAutomatically: return localized("Check for Updates Automatically")
        case .copyDiagnostics: return localized("Copy Diagnostics")
        case .reportProblem: return localized("Report a Problem…")
        case .acknowledgements: return localized("Acknowledgements…")
        case .quit: return localized("Quit Isla")
        }
    }

    /// The glyph at the head of the few rows that carry one (spec §10's
    /// boards): what the island shows, and the About section's plain rows.
    /// Every other row is its label alone — the single list wore a glyph on
    /// each row and read as a menu, which the grouped form is not.
    var icon: String? {
        switch self {
        case .charging: return SettingsIcon.showCharging
        case .headphones: return SettingsIcon.showHeadphones
        case .newTracks: return "music.note"
        case .lowBattery: return "battery.25percent"
        case .fullBattery: return "battery.100percent.bolt"
        case .recording: return "mic.fill"
        case .downloads: return "arrow.down.circle"
        case .agents: return "curlybraces"
        case .volumeAndBrightness: return "speaker.wave.2"
        case .copyDiagnostics: return SettingsIcon.copyDiagnostics
        case .reportProblem: return SettingsIcon.reportProblem
        case .acknowledgements: return "doc.text"
        default: return nil
        }
    }

    /// The `UserDefaults` key when the row is one stored value, else nil: a
    /// login item is macOS's, a shortcut is `HotKeyCenter`'s, a cover is
    /// `PrivacyMode`'s list, and a push button stores nothing.
    var key: String? {
        switch self {
        case .openOnHover: return NotchViewModel.opensOnHoverKey
        case .hoverDelay: return NotchViewModel.hoverDelayKey
        case .swipeToOpen: return NotchViewModel.swipeToOpenKey
        case .quietInFullScreen: return NotchViewModel.quietInFullScreenKey
        case .panelWidth: return NotchViewModel.bodyWidthKey
        case .charging: return NotchViewModel.chargingKey
        case .headphones: return NotchViewModel.headphonesKey
        case .newTracks: return NotchViewModel.newTracksKey
        case .lowBattery: return NotchViewModel.lowBatteryKey
        // Written by `LowPowerApproval` alone, once macOS has answered.
        case .lowPowerFromAlert: return LowPowerApproval.key
        case .fullBattery: return NotchViewModel.fullBatteryKey
        case .recording: return NotchViewModel.recordingKey
        case .downloads: return NotchViewModel.downloadsKey
        case .agents: return NotchViewModel.agentsKey
        case .volumeAndBrightness: return SettingsTable.volumeAndBrightnessKey
        case .clipboardHistory: return NotchViewModel.clipboardHistoryKey
        case .includeImages: return NotchViewModel.clipboardIncludeImagesKey
        case .keepPinned: return NotchViewModel.clipboardKeepPinnedKey
        case .coverClipboard, .coverTranslate: return PrivacyMode.key
        case .hideFromRecording: return NotchViewModel.hideFromCaptureKey
        case .musicOnly: return NotchViewModel.musicOnlyKey
        case .volumeAndOutput: return NotchViewModel.volumeAndOutputKey
        case .lyricBand: return NotchViewModel.lyricBandKey
        case .showLyrics: return NotchViewModel.showLyricsKey
        case .wordKaraoke: return LyricsStore.wordKaraokeEnabledKey
        case .showNextLineEarly: return LyricsStore.readAheadKey
        case .lyricDelay: return LyricsStore.offsetKey
        case .translateLyrics: return NotchViewModel.translateLyricsKey
        case .translateTo: return NotchViewModel.translateTargetKey
        case .lookUpLyricsOnline: return NotchViewModel.onlineLyricsKey
        case .showOnLockScreen: return NotchViewModel.showOnLockScreenKey
        case .cardStyle: return NotchViewModel.lockCardStyleKey
        case .restAsBanner: return NotchViewModel.restAsBannerKey
        case .cardSize: return NotchViewModel.lockCardSizeKey
        case .translateOnline: return NotchViewModel.onlineTranslationKey
        case .keepHistory: return NotchViewModel.translateKeepHistoryKey
        case .speakButton: return NotchViewModel.translateSpeakButtonKey
        case .saveClipboardScreenshots: return NotchViewModel.saveClipboardImagesKey
        case .showScreenCaptures: return NotchViewModel.importRecordingsKey
        case .checkForUpdatesAutomatically: return UpdateCheck.automaticKey
        default: return nil
        }
    }

    /// What the row holds when its key is absent — spec §10's brackets and §14.
    /// nil where the row stores nothing of its own.
    var defaultValue: SettingsDefault? {
        switch self {
        case .launchAtLogin: return .off
        case .openOnHover: return .off
        case .hoverDelay: return .number(NotchMetrics.openDelay)
        // On: the gesture is local, reaches nothing beyond the Mac, and is
        // heard only over the island's own hit region (owner, 2026-10-25).
        case .swipeToOpen: return .on
        case .quietInFullScreen: return .on
        case .panelWidth: return .number(Double(NotchMetrics.defaultBodyWidth))
        case .charging, .headphones, .newTracks: return .on
        // The battery's own alerts read only IOKit, like the charger: on.
        case .lowBattery, .fullBattery: return .on
        // It installs a sudoers rule and switches a system-wide setting:
        // off until chosen, and listed in spec §17 (AGENTS.md).
        case .lowPowerFromAlert: return .off
        // Both watch other apps — which one has the microphone, what lands in
        // Downloads — and Downloads asks macOS for the folder: off until
        // chosen (CLAUDE.md, hard constraints; checklist, Scope divergence).
        case .recording, .downloads: return .off
        // On: Isla watches nothing for it. It draws only what a link or a
        // shortcut hands it, and sends none of that anywhere.
        case .agents: return .on
        case .volumeAndBrightness: return .off
        case .clipboardHistory, .includeImages: return .on
        case .keepPinned: return .off
        case .coverClipboard, .coverTranslate: return .off
        case .hideFromRecording: return .on
        case .musicOnly, .volumeAndOutput, .lyricBand: return .on
        case .showLyrics, .wordKaraoke: return .off
        case .showNextLineEarly: return .text("auto")
        case .lyricDelay: return .number(0)
        case .translateLyrics: return .off
        case .translateTo: return .text("automatic")
        case .lookUpLyricsOnline: return .off
        case .showOnLockScreen, .restAsBanner: return .on
        case .cardStyle: return .text(NotchViewModel.LockCardStyle.clear.rawValue)
        case .cardSize: return .text(NotchViewModel.LockCardSize.compact.rawValue)
        case .translateOnline: return .off
        case .keepHistory: return .off
        case .speakButton: return .on
        case .saveClipboardScreenshots: return .off
        case .showScreenCaptures: return .on
        case .checkForUpdatesAutomatically: return .on
        default: return nil
        }
    }

    /// A switch's state in `defaults`: what is stored, or the default when
    /// nothing is. The one reading of "absent means the spec's default" —
    /// `NotchViewModel`'s accessors call it, so the form and the code that
    /// obeys the switch cannot disagree.
    func isOn(in defaults: UserDefaults) -> Bool {
        let fallback = defaultValue?.isOn ?? false
        guard let key, defaults.object(forKey: key) != nil else { return fallback }
        return defaults.bool(forKey: key)
    }

    /// Writes a switch. Where the row's key replaced an older one
    /// (`SettingsTable.renamedKeys`) the old key is written too, with the same
    /// value, for as long as it is listed there. `migrateRenamedKeys` copies an
    /// old value across once at launch and nothing carried a later choice back,
    /// so an older build run after this one found Charging on, in the state it
    /// had been left in before the update, however it had been turned since.
    func write(_ value: Bool, in defaults: UserDefaults) {
        guard let key else { return }
        defaults.set(value, forKey: key)
        if let legacy = SettingsTable.renamedKeys.first(where: { $0.new == key })?.old {
            defaults.set(value, forKey: legacy)
        }
    }
}

/// One thing the form lays down, top to bottom (spec §10; the boards' `form()`).
///
/// A flat list rather than a tree because the boards are one: a header, a group,
/// its footnote, a row of buttons, a gap. The view maps each to its spacing, so
/// the rhythm is stated once.
@MainActor
enum SettingsBlock: Equatable {
    /// A group header: 12 / semibold, title case (spec §10).
    case header(String)
    /// A card of rows, 28 tall, separated by inset hairlines.
    case group([SettingsRowID])
    /// 10.5 tertiary, wrapping, under the group it explains.
    case footnote(String)
    /// Push buttons at the form's trailing edge, outside any card, the way a
    /// Finder window's bottom bar and System Settings' "Advanced…" place them.
    case buttons([SettingsRowID])
    /// A row of its own, outside a card: the heads, the style previews.
    case free(SettingsRowID)
    case space(CGFloat)

    var rows: [SettingsRowID] {
        switch self {
        case .group(let rows), .buttons(let rows): return rows
        case .free(let row): return [row]
        case .header, .footnote, .space: return []
        }
    }
}

/// What the form needs to know to decide which blocks exist. A plain value, so
/// every branch of the table is a test with no view and no running player.
@MainActor
struct SettingsContext: Equatable {
    // General
    var hasBattery = true
    var offersVolumeAndBrightness = SettingsTable.shipsVolumeAndBrightness
    /// Volume and Brightness is on and Isla is not yet trusted for
    /// Accessibility (R5, spec §12): the one condition the "Accessibility" group
    /// exists for, as the Music section's failure groups exist for theirs. Never
    /// true while the setting is off or the permission is granted.
    var needsAccessibility = false
    /// Isla's own repair of a stale entry failed, or `MediaKeyHUD.staleEntryAfter`
    /// passed after it and the prompt with the permission still missing: the
    /// group then says how to clear the entry by hand. Never true unless
    /// `needsAccessibility` is.
    var staleAccessibilityEntry = false
    /// The permission is granted, the setting is on and macOS still passes the
    /// island no keys (`MediaKeyHUD.tapRefusedAfter`). The group above is for a
    /// missing permission and does not exist here; this is one footnote.
    var volumeKeysRefused = false
    var opensOnHover = false
    var launchNote: String? = nil
    /// The line under Click Alert for Low Power Mode: what switching it on
    /// asks, or what the last answer was (`LowPowerApproval.footnote`).
    var lowPowerNote = LowPowerApproval.footnote(isOn: false, note: nil)
    var offersLoginItems = false
    var followingYourMac: String? = nil
    // Privacy
    var clipboardHistoryOn = true
    var screenshotsKeepPolling = false
    // Shortcuts
    var shortcutNotes: [String] = []
    var canRestoreShortcuts = false
    // Music: the two failure groups, each only while its condition holds.
    var musicOnly = true
    var nowPlayingFailure: String? = nil
    var automation: [SettingsPane.AccessRow] = []
    /// The music apps installed on this Mac, in the order Settings lists them
    /// (`AppIcons.installedPlayers`). Empty draws no group: a header over a
    /// card with nothing in it says only that the list failed to load.
    var installedPlayers: [AppIcons.Installed] = []
    // Lyrics
    var delayIsSet = false
    var onlineLyrics = false
    var onlineTranslation = false
    var lyricsNotice: String? = nil
    var libraryHasFolders = false
    var hasUnassignedCorrections = false
    // Lock Screen
    var showOnLockScreen = true
    // Connections: the Spotify row's state (`SettingsPane.spotifyConnection`)
    // and the other services installed here (`PlayerConnections`). Only
    // filled while Connections is on screen.
    var spotify = SettingsPane.SpotifyConnectionState()
    var otherConnections: [PlayerConnections.Row] = []
    // About
    /// The update card and its buttons (`UpdatePresentation`).
    var update = UpdatePresentation.initial
    /// Check for Updates Automatically, as it stands: the line about what the
    /// check asks of GitHub is only true while it is on.
    var automaticUpdates = false
    var diagnosticsCopied = false
}

@MainActor
enum SettingsTable {
    /// Volume and Brightness (R5, spec §12) is a row of this table with a key and
    /// a default. R4 held it behind this one flag; **R5 flips it**, and the
    /// General group shows the row and its footnote, and the Accessibility group
    /// while the setting is on and Isla is not trusted.
    static let shipsVolumeAndBrightness = true
    static let volumeAndBrightnessKey = "island.showHUD"

    /// The sections, in the sidebar's order.
    static var sections: [SettingsSection] { SettingsSection.allCases }

    /// Where the form scrolls to show `row`: the header over the row's group
    /// when the group has one directly above it, else the group itself; nil
    /// when the row is not in `blocks` (hidden by the context, or another
    /// section's). An index into `blocks`, which is what the form ids its
    /// blocks by.
    static func anchor(of row: SettingsRowID, in blocks: [SettingsBlock]) -> Int? {
        guard let group = blocks.firstIndex(where: {
            if case .group(let rows) = $0 { return rows.contains(row) }
            return false
        }) else { return nil }
        if group > 0, case .header = blocks[group - 1] { return group - 1 }
        return group
    }

    /// The form of a section: every block it lays down, in order.
    static func blocks(for section: SettingsSection, context: SettingsContext? = nil) -> [SettingsBlock] {
        let c = context ?? SettingsContext()
        switch section {
        case .general: return general(c) + shortcuts(c)
        case .music: return music(c) + lyrics(c) + connections(c)
        case .lockScreen: return lockScreen(c)
        case .tools: return clipboard(c) + translate(c) + screenshots(c)
        case .privacy: return privacy(c)
        case .about: return about(c)
        }
    }

    /// The section's row identifiers, top to bottom.
    static func rows(for section: SettingsSection, context: SettingsContext? = nil) -> [SettingsRowID] {
        blocks(for: section, context: context).flatMap(\.rows)
    }

    // MARK: Sections

    private static func general(_ c: SettingsContext) -> [SettingsBlock] {
        var blocks: [SettingsBlock] = [.header(localized("General"))]
        var first: [SettingsRowID] = [.launchAtLogin, .openOnHover]
        // The hover delay is only worth a row while a hover is what opens the
        // panel; the default is nearly instant, which suits a real notch.
        if c.opensOnHover { first.append(.hoverDelay) }
        first += [.swipeToOpen, .panelWidth]
        blocks.append(.group(first))
        if let note = c.launchNote { blocks.append(.footnote(note)) }
        if c.offersLoginItems { blocks.append(.buttons([.openLoginItems])) }
        blocks.append(.footnote(localized("Click the notch to open the panel. Open on Hover also opens it when the pointer rests there.")))

        blocks.append(.header(localized("The Island Shows")))
        var shows: [SettingsRowID] = []
        // Only on a Mac with a battery to report on. Click Alert for Low Power
        // Mode sits under the alert it acts for, last, with its own footnote
        // (board `SettingsLowPowerApproval`), so the battery rows are a group
        // of their own. All of them: Fully Charged was left behind beside the
        // headphones when the group was split off.
        if c.hasBattery {
            blocks.append(.group([.charging, .fullBattery, .lowBattery, .lowPowerFromAlert]))
            blocks.append(.footnote(c.lowPowerNote))
        }
        shows += [.headphones, .newTracks, .recording, .downloads]
        if c.offersVolumeAndBrightness { shows.append(.volumeAndBrightness) }
        blocks.append(.group(shows))
        if c.offersVolumeAndBrightness {
            blocks.append(.footnote(localized("Volume and Brightness replaces the Mac’s own pop-up and needs Accessibility permission.")))
        }
        // Isla cannot see the volume keys until the permission is granted, and
        // says so here, in the section that asked for it — the same single
        // failure surface the Music section keeps for its own refusals. The group
        // is present only while the setting is on and the permission is missing.
        if c.offersVolumeAndBrightness, c.needsAccessibility {
            blocks += [
                .group([.accessibilityPermission]),
                .footnote(localized("Isla can’t see the volume keys yet. Until it can, the Mac shows its own pop-up.")),
            ]
            // Ad-hoc signing ties a grant to one build, so a list entry can
            // outlive the copy it was made for and read "on" while macOS
            // refuses this one. Isla now clears its own entry first
            // (`AccessibilityRepairing`, 2026-10-17); this by-hand line is the
            // fallback for a repair that failed or a prompt that brought
            // nothing.
            if c.staleAccessibilityEntry {
                blocks.append(.footnote(localized(
                    "Already switched on in the list? macOS may be holding a permission from an older copy of Isla. Select Isla, remove it with −, then switch Volume and Brightness off and on again."
                )))
            }
        }
        // Trusted, yet macOS will not make the tap: the one failure the groups
        // above cannot name. Without this the Mac's own pop-up kept showing and
        // nothing said why.
        if c.offersVolumeAndBrightness, c.volumeKeysRefused, !c.needsAccessibility {
            blocks.append(.footnote(localized(
                "Isla has the permission but macOS isn’t passing it the volume and brightness keys yet. Switch Volume and Brightness off and on again; if that doesn’t help, restart the Mac."
            )))
        }
        // The one activity other software starts: any script, app or link can
        // open `isla://agent/…`, so the row says who it is that speaks here,
        // and that what they say goes no further. Without a row the only
        // answer to a tool that misbehaved was Dismiss, each time.
        blocks += [
            .group([.agents]),
            .footnote(localized("Shows what an agent, script or shortcut tells Isla, and when it needs you. Isla sends none of it off this Mac.")),
        ]
        // Last, under everything it can hold back. It sat among the ways to
        // open the panel with no footnote, and which alerts it quiets was not
        // to be guessed: the battery's and a timer's are not among them
        // (`NotchController.momentsAreQuiet(presentingOnly:)`).
        blocks += [
            .group([.quietInFullScreen]),
            .footnote(localized("New tracks, headphones, updates and agent requests stay quiet while an app is full screen. Battery and timer alerts still show.")),
        ]
        // Why the island moves or looks the way it does when the Mac asks for
        // less motion, less transparency or more contrast (M-34).
        if let following = c.followingYourMac { blocks.append(.footnote(following)) }
        return blocks
    }

    /// Tools' first page: the clipboard history and what it keeps. It sat under
    /// Privacy until the design target, which keeps there only what hides
    /// Isla's contents from other eyes.
    private static func clipboard(_ c: SettingsContext) -> [SettingsBlock] {
        var blocks: [SettingsBlock] = [
            .header(localized("Clipboard")),
            .group([.clipboardHistory, .includeImages, .keepPinned]),
        ]
        if !c.clipboardHistoryOn {
            blocks.append(.footnote(SettingsPane.clipboardOffNote(imagesOn: c.screenshotsKeepPolling)))
        }
        blocks.append(.footnote(SettingsPane.clipboardMemoryNote))
        return blocks
    }

    private static func privacy(_ c: SettingsContext) -> [SettingsBlock] {
        [
            .header(localized("Cover")),
            .group([.coverClipboard, .coverTranslate]),
            .footnote(SettingsPane.privacyCoversNote),
            .group([.hideFromRecording]),
            .footnote(SettingsPane.hideFromCaptureNote),
        ]
    }

    private static func shortcuts(_ c: SettingsContext) -> [SettingsBlock] {
        var blocks: [SettingsBlock] = [
            .header(localized("Keyboard Shortcuts")),
            .group([.shortcutOpenPanel, .shortcutClipboard, .shortcutLyrics, .shortcutTranslate]),
        ]
        for note in c.shortcutNotes { blocks.append(.footnote(note)) }
        blocks.append(.footnote(localized("Click a shortcut, then press the new keys. Delete clears it, Escape cancels.")))
        if c.canRestoreShortcuts { blocks.append(.buttons([.restoreShortcuts])) }
        return blocks
    }

    /// The Music section, and the only place Settings says a failure (spec §10:
    /// "one failure surface"): the reader being down, then a player Isla is not
    /// allowed to control, each a group of its own and each present only while
    /// its condition holds, above everything — while the reader is down, every
    /// switch under them describes music the island cannot see.
    private static func music(_ c: SettingsContext) -> [SettingsBlock] {
        var blocks: [SettingsBlock] = []
        if let failure = c.nowPlayingFailure {
            blocks += [
                .header(localized("Now Playing")),
                .group([.nowPlayingReader]),
                .footnote(failure),
            ]
        }
        // A player that is merely not running says nothing, and one that is
        // allowed needs nothing: the group is for a refusal, and carries the
        // state of every player Isla read so the refused one has its company.
        if c.automation.contains(.openAutomationSettings) {
            blocks += [
                .header(localized("Automation")),
                .group([.automationStatus, .automationPermission]),
            ]
            for case let .note(text) in c.automation { blocks.append(.footnote(text)) }
        }
        blocks += [
            .header(localized("Music")),
            .group([.musicOnly]),
            .footnote(c.musicOnly
                ? localized("Videos and films stay off the island.")
                : localized("Anything playing shows on the island, videos included.")),
        ]
        blocks += playersOnThisMac(c)
        blocks += [
            .header(localized("In the Player")),
            .group([.volumeAndOutput, .lyricBand]),
            .footnote(localized("Output Button puts the sound output menu in the player. Lyric Band is the sung line and the next one, under the title.")),
        ]
        return blocks
    }

    /// The apps Isla recognises as music players, each with its real icon, and
    /// what Music Only does with them — written from `MediaSourcePolicy.allows`,
    /// the only place the island asks: a music or podcast app is always shown
    /// (rule 1), Telegram is shown for a song and not for a video (rule 3), any
    /// other app is shown when it labels what it plays as audio (rule 2), and
    /// with Music Only off nothing is filtered at all. Read-only: the list is a
    /// statement about the Mac, not a setting.
    ///
    /// This group's footnote is the one place the rule is stated. Music Only's
    /// own footnote used to say "Music apps, podcasts, and songs in Telegram
    /// still show" a screen's height above this one, and with Music Only on the
    /// two sat back to back saying nearly the same thing twice; Music Only's now
    /// says only what it hides, and with Music Only off this group has no
    /// footnote because "Anything playing shows" already says it.
    static func playersOnThisMac(_ c: SettingsContext) -> [SettingsBlock] {
        guard !c.installedPlayers.isEmpty else { return [] }
        var blocks: [SettingsBlock] = [
            .header(SettingsRowID.installedPlayers.title),
            .group([.installedPlayers]),
        ]
        if let note = playersNote(musicOnly: c.musicOnly, players: c.installedPlayers) {
            blocks.append(.footnote(note))
        }
        return blocks
    }

    static func playersNote(musicOnly: Bool, players: [AppIcons.Installed]) -> String? {
        guard musicOnly else { return nil }
        if players.contains(where: { MediaSourcePolicy.mixedApps.contains($0.bundleID) }) {
            return localized("These players always show, except Telegram, which shows songs but not videos. Any other app shows when it says it is playing audio.")
        }
        return localized("These players always show. Any other app shows when it says it is playing audio.")
    }

    private static func lyrics(_ c: SettingsContext) -> [SettingsBlock] {
        var blocks: [SettingsBlock] = [
            .header(localized("Lyrics")),
            .group([.showLyrics, .wordKaraoke, .showNextLineEarly]),
            .footnote(localized("The island's one-line lyric turns to the next line a little before it is sung; Auto gives longer lines more time. Highlight timing does not change.")),
            .group([.lyricDelay]),
        ]
        if c.delayIsSet { blocks.append(.buttons([.resetLyricDelay])) }
        blocks += [
            .footnote(localized("Negative shows lyrics earlier; positive, later.")),
            .header(localized("Translation")),
            .group([.translateLyrics, .translateTo]),
            .footnote(LyricTranslation.settingsNote(onlineEnabled: c.onlineTranslation)),
            .header(localized("Online")),
            .group([.lookUpLyricsOnline]),
            // Off, it speaks for this switch alone. "Lyrics stay on this Mac."
            // was false with Translate Lyrics and Translate Online on: lines
            // the Mac cannot translate go to MyMemory (`LyricTranslation`),
            // as the Translation footnote just above says.
            .footnote(c.onlineLyrics
                ? localized("Asks LRCLIB for tracks no local file matches. It sends the title, artist, album and length — nothing about you.")
                : localized("Isla does not look up lyrics online.")),
            .header(localized("Local Lyrics Library")),
            .buttons([.openLyricsFolder, .addLyricsFolder, .importLRC]),
        ]
        // Why the last Import LRC…, Add Lyrics Folder… or Rescan did not work.
        if let notice = c.lyricsNotice { blocks.append(.footnote(notice)) }
        if c.libraryHasFolders { blocks.append(.group([.libraryFolders])) }
        blocks += [
            .buttons([.rescanLocalLyrics]),
            .space(6),
            .buttons([.clearImportedLyrics]),
            .buttons([.clearBindings]),
        ]
        if c.hasUnassignedCorrections {
            blocks += [.header(localized("Timing Without a Song")), .group([.unassignedCorrections])]
        }
        return blocks
    }

    private static func lockScreen(_ c: SettingsContext) -> [SettingsBlock] {
        var blocks: [SettingsBlock] = [
            .header(localized("Lock Screen")),
            .group([.showOnLockScreen]),
        ]
        // Only worth offering while there is a card to finish.
        guard c.showOnLockScreen else { return blocks }
        blocks += [
            .header(localized("Card Style")),
            .free(.cardStyle),
            .footnote(localized("Automatic tints the card with the cover and reads the wallpaper behind it. With Reduce Transparency it is Solid.")),
            .group([.restAsBanner, .cardSize]),
            .footnote(localized("The card waits as a slim banner under the clock; click it to open.")),
        ]
        return blocks
    }

    private static func translate(_ c: SettingsContext) -> [SettingsBlock] {
        [
            .header(localized("Translate")),
            .group([.translateOnline]),
            // Which languages that is depends on the system: below macOS 26 it
            // is all of them.
            .footnote(c.onlineTranslation ? Translator.onlineNote() : localized("Translations stay on this Mac.")),
            .group([.keepHistory, .speakButton]),
            .footnote(localized("History keeps your last 20 translations in memory. Speak reads a translation aloud with the system voice.")),
            .buttons([.translationLanguages]),
        ]
    }

    /// Connections (2026-10-25): one group, one row per service — Apple Music
    /// and Spotify always, Import under Spotify only when there is an account
    /// to bring across, then every other service installed here. No footnote:
    /// each row says what is true in its own second line, and a Spotify
    /// failure is the one line under the Spotify row (one failure surface;
    /// the person acted on that row, so that row answers).
    private static func connections(_ c: SettingsContext) -> [SettingsBlock] {
        var rows: [SettingsRowID] = [.appleMusicConnection, .spotifyConnection]
        if c.spotify.offersImport { rows.append(.spotifyImport) }
        if !c.otherConnections.isEmpty { rows.append(.otherConnections) }
        return [.header(localized("Connections")), .group(rows)]
    }

    private static func screenshots(_ c: SettingsContext) -> [SettingsBlock] {
        [
            .header(localized("Screenshots")),
            .group([.saveClipboardScreenshots, .showScreenCaptures]),
            .buttons([.showScreenshotsFolder, .clearScreenshotsFolder]),
        ]
    }

    private static func about(_ c: SettingsContext) -> [SettingsBlock] {
        var blocks: [SettingsBlock] = [.free(.aboutHead), .free(.updatePanel)]
        // The buttons that make sense for the state the card is in, under it at
        // the trailing edge, the way System Settings puts Software Update's.
        if !c.update.actions.isEmpty { blocks.append(.buttons(c.update.actions)) }
        for note in c.update.footnotes { blocks.append(.footnote(note)) }
        blocks.append(.group([.checkForUpdatesAutomatically]))
        // Only while the switch is on: with it off nothing is asked of GitHub,
        // and the line used to say it was asked all the same. It names the
        // real interval (`UpdateCheck.automaticInterval`): the check went
        // hourly on 2026-10-20 and this line, the one place the app says how
        // often it contacts GitHub, went on saying once a day.
        if c.automaticUpdates {
            blocks.append(.footnote(localized("Asks GitHub once an hour for the latest version. It sends nothing about you.")))
        }
        blocks.append(.group([.copyDiagnostics, .reportProblem, .acknowledgements]))
        if c.diagnosticsCopied {
            blocks.append(.footnote(localized("Copied. It lists versions, settings and Isla's own log, and nothing you played, copied or translated.")))
        }
        blocks.append(.free(.quit))
        return blocks
    }

    // MARK: The one-time key rename (spec §10, last paragraph)

    /// Old key, new key: the three labels spec §10 renames — "Show Charging" to
    /// "Charging", "Show Headphones Connecting" to "Headphones Connecting",
    /// "Peek at New Tracks" to "New Tracks" — keep their meaning and get new keys.
    static let renamedKeys: [(old: String, new: String)] = [
        (NotchViewModel.legacyShowChargingKey, NotchViewModel.chargingKey),
        (NotchViewModel.legacyShowHeadphonesKey, NotchViewModel.headphonesKey),
        (NotchViewModel.legacySneakPeekKey, NotchViewModel.newTracksKey),
    ]
}
