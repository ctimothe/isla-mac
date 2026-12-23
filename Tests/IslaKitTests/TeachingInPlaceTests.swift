import AppKit
import SwiftUI
import XCTest
@testable import IslaKit

/// What the app teaches and where (review 2026-12-23): the welcome's three
/// gestures under one name for the place, and the rest once, on the page it
/// belongs to. And the language a translation carries for VoiceOver.
@MainActor
final class TeachingInPlaceTests: XCTestCase {
    override func tearDown() {
        LabLocalization.use("en")
        super.tearDown()
    }

    // MARK: - The welcome

    /// "Click the island to open it" stood beside "Click the notch to come
    /// back": one thing under two names, on the first screen anybody sees.
    func testTheWelcomeCallsThePlaceByOneName() {
        let copy = WelcomePane.Copy.english
        for text in [copy.click, copy.drag, copy.comeBack] {
            XCTAssertTrue(text.contains("notch"), text)
        }
        for text in copy.all {
            XCTAssertFalse(text.localizedCaseInsensitiveContains("island"), text)
        }
    }

    /// The dots carry no names, so the swipe line has to name what lies behind
    /// them: every page but the one a person is already on, by its own title.
    func testTheSwipeLineNamesTheOtherPages() {
        let swipe = WelcomePane.Copy.english.swipe
        for page in NotchViewModel.Surface.pages where page != .player {
            XCTAssertTrue(swipe.contains(page.title), "\(page.title) is missing from \(swipe)")
        }
    }

    /// Each gesture is two lines at most in its column, at every panel width in
    /// both languages.
    func testEachGestureTakesTwoLinesAtMost() {
        for language in ["en", "ru"] {
            LabLocalization.use(language)
            let copy = WelcomePane.Copy.fromTables
            for width in [CGFloat(480), 560, 620] {
                let room = WelcomePane.columns(bodyWidth: width).legend - WelcomePane.tileSide - WelcomePane.tileGap
                for text in [copy.click, copy.swipe, copy.drag] {
                    let one = height("Ag", size: 13, weight: .medium, width: room)
                    let all = height(text, size: 13, weight: .medium, width: room)
                    XCTAssertLessThan(all, one * 2.5, "\(language) at \(width): \(text)")
                }
            }
        }
    }

    // MARK: - Translate

    /// The empty source's two lines fit over Paste at every width in both
    /// languages.
    func testTheEmptySourcesHintClearsPaste() {
        for language in ["en", "ru"] {
            LabLocalization.use(language)
            for width in [CGFloat(480), 560, 620] {
                let card = TranslateLayout.sourceCard(bodyWidth: width)
                let text = TranslateLayout.sourceText(card: card)
                let tall = height(localized("Type or paste text"), size: TranslateLayout.textSize, weight: .regular, width: text.width)
                    + 4 + height(localized("Or drag text to the notch."), size: Theme.TypeRole.caption.size, weight: .regular, width: text.width)
                XCTAssertLessThan(text.minY + 1 + tall, TranslateLayout.paste(card: card).minY, "\(language) at \(width)")
            }
        }
    }

    /// History with nothing kept is the empty page: a title and a line, and no
    /// "Recent" heading nothing.
    func testAnEmptyHistoryIsTheEmptyPage() async {
        let rig = TranslateRig(keepHistory: true)
        defer { rig.release() }
        let pane = TranslatePane(
            translator: rig.translator, privacy: rig.privacy, wantsKeyboard: .constant(false),
            showsHistory: .constant(true)
        )
        let root = await AXProbe.tree(of: pane, size: CGSize(width: 560, height: TranslateLayout.contentHeight))
        func shows(_ text: String) -> Bool { !root.all { $0.value == text || $0.label == text }.isEmpty }
        XCTAssertTrue(shows("No translations yet"), root.dump)
        XCTAssertTrue(shows("What you translate will appear here."), root.dump)
        XCTAssertFalse(shows("Recent"), root.dump)
    }

    // MARK: - The language VoiceOver is told

    func testATranslationCarriesItsLanguageAndTheLineCarriesNone() {
        let label = SpokenLanguage.pair("Good morning", separator: ". ", translation: "Guten Morgen", language: "de")
        XCTAssertEqual(String(label.characters), "Good morning. Guten Morgen")
        let marked = label.runs.filter { $0.languageIdentifier != nil }
        XCTAssertEqual(marked.map { String(label[$0.range].characters) }, ["Guten Morgen"])
        XCTAssertEqual(marked.first?.languageIdentifier, "de")
    }

    func testAnUnknownLanguageIsNotGuessed() {
        let label = SpokenLanguage.pair("Привет", separator: ". ", translation: "Hello", language: nil)
        XCTAssertTrue(label.runs.allSatisfy { $0.languageIdentifier == nil })
    }

    private func height(_ text: String, size: CGFloat, weight: Font.Weight, width: CGFloat) -> CGFloat {
        NSHostingView(rootView: Text(text).islandFont(size, weight: weight)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: width, alignment: .topLeading)).fittingSize.height
    }
}
