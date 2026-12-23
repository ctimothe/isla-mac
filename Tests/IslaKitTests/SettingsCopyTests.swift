import XCTest
@testable import IslaKit

/// What Settings promises, held against the switches it speaks for (copy and
/// design reviews of 2026-12-23): the notes about what leaves the Mac, the row
/// for agents, and the questions on the buttons that delete.
@MainActor
final class SettingsCopyTests: XCTestCase {
    override func tearDown() {
        ArmedConfirmations.shared.disarmAll()
        super.tearDown()
    }

    /// The footnote directly under a row's group, if it has one.
    private func footnote(
        under row: SettingsRowID, in section: SettingsSection, _ context: SettingsContext
    ) -> String? {
        let blocks = SettingsTable.blocks(for: section, context: context)
        guard let group = blocks.firstIndex(where: { $0.rows.contains(row) }),
              blocks.indices.contains(group + 1),
              case .footnote(let text) = blocks[group + 1] else { return nil }
        return text
    }

    /// "Lyrics stay on this Mac." stood under Look Up Lyrics Online whenever
    /// that switch was off, and was false with Translate Online on: the lines
    /// the Mac cannot translate are sent, as the footnote above it says. With
    /// the lookup off the note speaks of the lookup alone, whatever else is on.
    func testTheNoteUnderLyricLookupSpeaksForThatSwitchAlone() {
        for online in [false, true] {
            for translation in [false, true] {
                var context = SettingsContext()
                context.onlineLyrics = online
                context.onlineTranslation = translation
                let note = footnote(under: .lookUpLyricsOnline, in: .music, context)
                let off = localized("Isla does not look up lyrics online.")
                if online {
                    XCTAssertTrue(note?.contains("LRCLIB") ?? false, note ?? "no note")
                } else {
                    XCTAssertEqual(note, off, "translation \(translation)")
                }
            }
        }
    }

    /// Agents and Scripts: a switch among what the island shows, on until
    /// turned off, under the key the island reads, with a note of its own.
    func testAgentsHaveASwitchAndANote() throws {
        XCTAssertEqual(SettingsRowID.agents.key, "island.agents")
        XCTAssertEqual(SettingsRowID.agents.title, localized("Agents and Scripts"))

        let name = "com.ctimothe.isla.settingscopy.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertTrue(SettingsRowID.agents.isOn(in: defaults), "absent means on")
        SettingsRowID.agents.write(false, in: defaults)
        XCTAssertFalse(SettingsRowID.agents.isOn(in: defaults))

        for hasBattery in [true, false] {
            var context = SettingsContext()
            context.hasBattery = hasBattery
            XCTAssertNotNil(footnote(under: .agents, in: .general, context))
        }
    }

    /// Quiet in Full Screen sits under what it quiets, after every row of The
    /// Island Shows and before the shortcuts, and says which alerts those are.
    func testQuietInFullScreenSitsUnderWhatItQuiets() throws {
        let context = SettingsContext()
        let rows = SettingsTable.rows(for: .general, context: context)
        let quiet = try XCTUnwrap(rows.firstIndex(of: .quietInFullScreen))
        for row in [SettingsRowID.newTracks, .headphones, .agents, .lowBattery] {
            XCTAssertLessThan(try XCTUnwrap(rows.firstIndex(of: row)), quiet, "\(row)")
        }
        XCTAssertLessThan(quiet, try XCTUnwrap(rows.firstIndex(of: .shortcutOpenPanel)))
        XCTAssertNotNil(footnote(under: .quietInFullScreen, in: .general, context))
    }

    /// The one action here that cannot be undone says so, and the one that
    /// deletes no file does not claim to: all of them asked "Delete These
    /// Files". One press each, which only asks.
    func testEachClearButtonAsksAboutWhatItDoes() async throws {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        for (row, question) in [
            (SettingsRowID.clearImportedLyrics, localized("Delete Permanently")),
            (SettingsRowID.clearBindings, localized("Reset Matches and Timing")),
        ] {
            XCTAssertNotEqual(row.title, question, "the first press has to change the button")
            let root = await SettingsFixture.tree(isolated, section: .music, height: 2600)
            let button = try XCTUnwrap(root.all(role: "AXButton").first { $0.label == row.title }, root.dump)
            XCTAssertTrue(button.press())
            let armed = await root.reread()
            XCTAssertTrue(armed.all(role: "AXButton").contains { $0.label == question }, armed.dump)
            ArmedConfirmations.shared.disarmAll()
        }
    }
}
