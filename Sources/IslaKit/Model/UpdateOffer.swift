import Foundation

/// The island's update alert (spec §19.5 f): a release Update Now can install,
/// offered once per version at the first idle moment, with a choice of Later
/// or Install.
///
/// Settings › About already offered every update, behind a gear's badge, and
/// nothing on the island said one was there. With the local feed the owner's
/// own Mac follows each change as it is made (plan 2026-10-19), and the island
/// is where it is offered: one click from a published build to the running
/// app, without opening anything.
struct UpdateOffer: Equatable {
    let release: UpdateCheck.Release
    /// The first sentence of the release's notes, or nil when they say
    /// nothing a line could carry.
    let summary: String?

    init(release: UpdateCheck.Release) {
        self.release = release
        summary = Self.summary(of: release.notes)
    }

    var version: String { release.version }

    /// The line under the title: the first sentence of the notes' first line
    /// of prose. The notes are Markdown — GitHub's, or the publish script's
    /// list of commit subjects — so headings, rules and code fences are passed
    /// over, a list marker is taken off, and inline markup (emphasis, code,
    /// links) is read as the text it marks. Truncating it to the alert's width
    /// is the view's; this only picks the words.
    nonisolated static func summary(of notes: String) -> String? {
        var inFence = false
        for raw in notes.components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") || line.hasPrefix("~~~") {
                inFence.toggle()
                continue
            }
            guard !inFence, !line.isEmpty, !line.hasPrefix("#"), !line.hasPrefix(">") else { continue }
            // A rule (---, ***, ___) is not prose.
            if line.count >= 3, Set(line.replacingOccurrences(of: " ", with: "")).count == 1,
               let mark = line.first, "-*_".contains(mark) { continue }
            line = droppingListMarker(line)
            let plain = (try? AttributedString(
                markdown: line, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            )).map { String($0.characters) } ?? line
            let sentence = firstSentence(plain).trimmingCharacters(in: .whitespaces)
            if !sentence.isEmpty { return sentence }
        }
        return nil
    }

    /// "- ", "* ", "+ " or "12. " at the start of a line.
    private nonisolated static func droppingListMarker(_ line: String) -> String {
        for marker in ["- ", "* ", "+ "] where line.hasPrefix(marker) {
            return String(line.dropFirst(marker.count)).trimmingCharacters(in: .whitespaces)
        }
        let digits = line.prefix { $0.isNumber }
        if !digits.isEmpty, line.dropFirst(digits.count).hasPrefix(". ") {
            return String(line.dropFirst(digits.count + 2)).trimmingCharacters(in: .whitespaces)
        }
        return line
    }

    /// Up to and including the first full stop, question or exclamation mark
    /// that ends a sentence — one followed by a space or the end of the line,
    /// so "0.3.1" and "e.g.x" are not cut.
    private nonisolated static func firstSentence(_ text: String) -> String {
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(after: index)
            if ".!?。".contains(text[index]), next == text.endIndex || text[next] == " " {
                return String(text[...index])
            }
            index = next
        }
        return text
    }
}

/// Which version the island has had its answer about (spec §19.5 f: "that
/// version is not offered here again"). One version, the last answered; an
/// older one counts as answered with it, so a feed rolled back is not offered
/// over the build the owner already declined.
///
/// Later, the alert's 20 s running out, Settings and Quit Isla are answers.
/// Install is not, until it ends: a Mac that restarts mid-install, or an
/// install that fails and is left there, is asked again. A successful install
/// relaunches as the new version, and there is nothing left to offer.
struct UpdateOfferMemory {
    static let key = "updates.offeredVersion"

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var answered: String? { defaults.string(forKey: Self.key) }

    /// Whether the island still owes `version` its offer.
    func isUnanswered(_ version: String) -> Bool {
        guard let answered else { return true }
        return UpdateCheck.isNewer(version, than: answered)
    }

    func remember(_ version: String) {
        defaults.set(version, forKey: Self.key)
    }
}

/// What a button on the update alert asks for.
enum UpdateAlertAction: Equatable {
    case later, install, tryAgain, settings, quit
}

/// What the update alert shows, by where the installer is (spec §19.5 f, and
/// plan 2026-10-19 for what happens after Install, on which the spec is
/// silent): the offer, the install under way, a failure, an update this copy
/// cannot install for itself, and an update in place that needs Isla quit.
/// Pure, so each stage is a test (`UpdateOfferTests`).
enum UpdateAlertStage: Equatable {
    /// Later, Install.
    case offer
    /// No buttons: the install runs, and the bar says how far it is. The step
    /// takes the title's place ("Downloading Isla 0.5.1…", "Installing…") and
    /// `line` the line under it — a download's bytes, else what Isla does at
    /// the end — as the canvas's boards draw them. `progress` is the
    /// download's fraction, full for the steps after it.
    case working(title: String, line: String?, progress: Double)
    /// Later, Try Again, with the reason Settings would give.
    case failed(String)
    /// Later, Settings: the card there has the download page.
    case manual(String)
    /// Later, Quit Isla.
    case restartNeeded

    /// The release the installer is working on is the offer's, or the
    /// installer is busy and Install would be ignored anyway; otherwise the
    /// offer stands — a failure left over from an older release is not this
    /// one's.
    @MainActor
    static func make(phase: UpdateInstaller.Phase, installerRelease: UpdateCheck.Release?, offer: UpdateOffer) -> UpdateAlertStage {
        guard phase.isBusy || installerRelease?.version == offer.version else { return .offer }
        let restartNote = localized("Isla restarts when it is done.")
        switch phase {
        case .idle:
            return .offer
        case .downloading(let received, let total):
            let fraction = total > 0 ? min(max(Double(received) / Double(total), 0), 1) : 0
            // The installer's own release: busy with another one, it is that
            // one being downloaded, whatever the alert offers. With no size
            // announced there are no bytes to count against, and the line is
            // the one the later steps have.
            return .working(
                title: localized("Downloading Isla %@…", installerRelease?.version ?? offer.version),
                line: total > 0 ? bytes(received: received, total: total) : restartNote,
                progress: fraction
            )
        case .verifying:
            return .working(title: localized("Verifying…"), line: restartNote, progress: 1)
        case .installing:
            return .working(title: localized("Installing…"), line: restartNote, progress: 1)
        case .relaunching:
            return .working(title: localized("Restarting Isla…"), line: nil, progress: 1)
        case .restartNeeded:
            return .restartNeeded
        case .failed(.cancelled):
            return .offer
        case .failed(let failure):
            return .failed(UpdatePresentation.reason(failure))
        case .manualOnly(let reason):
            return .manual(
                reason.isLocation
                    ? localized("Isla can't update itself from this location.")
                    : localized("This update can only be installed from its download page.")
            )
        }
    }

    /// "3.1 MB of 6.2 MB": the line Settings › About draws under its bar.
    @MainActor
    private static func bytes(received: Int64, total: Int64) -> String {
        localized("%@ of %@", UpdatePresentation.size(min(received, total)), UpdatePresentation.size(total))
    }

    /// The title: "Isla %@ is ready" until Install is pressed, then the step,
    /// which is also what the progress bar is named by.
    @MainActor
    func title(offerVersion: String) -> String {
        if case .working(let title, _, _) = self { return title }
        return localized("Isla %@ is ready", offerVersion)
    }

    /// The lines under the title, in order. The offer: the release's summary
    /// (one line, cut at its tail) and what Install will do, which may wrap;
    /// the summary is the one that gives way when the two do not fit. The
    /// install under way: its one line. A failure, a manual update and a
    /// restart: what happened.
    @MainActor
    func lines(summary: String?) -> [UpdateAlertTextFlow.Line] {
        switch self {
        case .offer:
            var lines: [UpdateAlertTextFlow.Line] = []
            if let summary { lines.append(.init(text: summary, wraps: false)) }
            lines.append(.init(text: localized("Isla restarts when it is done."), wraps: true))
            return lines
        case .working(_, let line, _):
            return line.map { [.init(text: $0, wraps: true)] } ?? []
        case .failed(let text), .manual(let text):
            return [.init(text: text, wraps: true)]
        case .restartNeeded:
            return [.init(text: localized("Isla has been updated. Quit Isla and open it again to finish."), wraps: true)]
        }
    }

    /// The default button, on the right; nil while the install runs. Later is
    /// on the left whenever there is a default.
    var primary: UpdateAlertAction? {
        switch self {
        case .offer: return .install
        case .working: return nil
        case .failed: return .tryAgain
        case .manual: return .settings
        case .restartNeeded: return .quit
        }
    }

    /// The download's fraction while it runs, full for the steps after it.
    var progress: Double? {
        if case .working(_, _, let progress) = self { return progress }
        return nil
    }

    /// Only the offer folds by itself. Once Install is pressed the alert is
    /// the install's, and a failure or a restart waits for its answer.
    var isTimed: Bool { self == .offer }
}

extension UpdateAlertAction {
    @MainActor
    var title: String {
        switch self {
        case .later: return localized("Later")
        case .install: return localized("Install")
        case .tryAgain: return localized("Try Again")
        case .settings: return localized("Settings")
        case .quit: return localized("Quit Isla")
        }
    }
}
