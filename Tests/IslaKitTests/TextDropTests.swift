import XCTest
@testable import IslaKit

/// Dragging selected text onto the notch opens Translate directly without copying.
@MainActor
final class TextDropTests: XCTestCase {
    func testNormalizedDraggedTextTrimsAndRejectsBlankStrings() {
        XCTAssertNil(NotchRootView.normalizedDraggedText(nil))
        XCTAssertNil(NotchRootView.normalizedDraggedText(""))
        XCTAssertNil(NotchRootView.normalizedDraggedText("   \n\t  "))
        XCTAssertEqual(NotchRootView.normalizedDraggedText("  Bonjour le monde \n"), "Bonjour le monde")
    }

    func testTextWellSpansBothFileWellsExactly() {
        for width: CGFloat in [480, 560, 620] {
            let keep = ShelfDropTarget.well(.keep, bodyWidth: width)
            let airDrop = ShelfDropTarget.well(.airDrop, bodyWidth: width)
            let text = ShelfDropTarget.textWell(bodyWidth: width)
            XCTAssertEqual(text.minX, keep.minX, accuracy: 0.001)
            XCTAssertEqual(text.maxX, airDrop.maxX, accuracy: 0.001)
            XCTAssertEqual(text.minY, keep.minY, accuracy: 0.001)
            XCTAssertEqual(text.height, keep.height, accuracy: 0.001)
        }
    }

    func testEndingDropTargetClearsTextDropFlag() throws {
        let geometry = try XCTUnwrap(NotchGeometry.current())
        let vm = NotchViewModel(geometry: geometry, stores: NotchStores())
        vm.isTextDropTargeted = true
        vm.isDropTargeted = true
        XCTAssertEqual(vm.presented, .drop)
        XCTAssertTrue(vm.isTextDropTargeted)

        vm.isDropTargeted = false
        XCTAssertFalse(vm.isTextDropTargeted)
    }

    func testRootViewRegistersPlainTextAlongsideFileDragTypes() {
        let root = NotchRootView(frame: CGRect(x: 0, y: 0, width: 700, height: 444))
        XCTAssertTrue(root.registeredDraggedTypes.contains(.fileURL))
        XCTAssertTrue(root.registeredDraggedTypes.contains(.string))
    }
}
