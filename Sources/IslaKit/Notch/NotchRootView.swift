import AppKit
import UniformTypeIdentifiers

/// Content view of the panel. Everything outside `activeRect` is click-through,
/// so the window can stay at its full expanded size while the panel is collapsed.
final class NotchRootView: NSView {
    /// Interactive area, in window coordinates.
    /// A rect that touches the window's top edge, grown past it.
    ///
    /// The window's top is the display's, and a click with the pointer parked
    /// on it arrives exactly on the rect's `maxY` — which `contains` excludes,
    /// so `hitTest` threw away the one click aimed straight at the notch. The
    /// window cannot receive a point above its own top, so the growth claims
    /// nothing else.
    static func reachingTopEdge(_ rect: CGRect, windowHeight: CGFloat) -> CGRect {
        guard rect.maxY >= windowHeight else { return rect }
        return CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + topEdgeReach)
    }

    /// How far past the window's top `reachingTopEdge` takes a rect.
    static let topEdgeReach: CGFloat = 2

    var activeRect: CGRect = .zero {
        didSet {
            guard activeRect != oldValue else { return }
            refreshCursorArea()
        }
    }

    /// The Shelf's bubble beside the island while it shows, else zero (spec
    /// §19.7). A rect of its own rather than a wider `activeRect`: the 16 pt
    /// between the two is the menu bar's, and a union would take its clicks.
    var bubbleRect: CGRect = .zero {
        didSet {
            guard bubbleRect != oldValue else { return }
            refreshCursorArea()
        }
    }

    /// The hosting view that draws the island itself (`NotchStage`). The
    /// outline's layer views sit under and over it, so "the first subview" is
    /// not the island any more, and the controller's geometry check asks for it
    /// by name.
    weak var islandHosting: NSView?

    private var cursorArea: NSTrackingArea?
    private var bubbleCursorArea: NSTrackingArea?

    /// Region that answers a hover with a nudge instead of opening.
    ///
    /// Used only while the Mac is locked, where the island is deliberately
    /// visible but deliberately inert — nothing may open over the shield. A
    /// hover there previously did nothing whatsoever, which reads as the app
    /// being broken rather than as a decision. A tracking area is the right
    /// instrument: it reports the pointer arriving without the panel having to
    /// poll for it, and the lock path stops the pointer sampler on purpose.
    var lockedHoverRect: CGRect = .zero {
        didSet {
            guard lockedHoverRect != oldValue else { return }
            refreshLockedHoverArea()
        }
    }
    /// Raised when the pointer enters that region.
    /// True on entering the region, false on leaving.
    var onLockedHover: ((Bool) -> Void)?
    private var lockedHoverArea: NSTrackingArea?

    private func refreshLockedHoverArea() {
        if let lockedHoverArea {
            removeTrackingArea(lockedHoverArea)
            self.lockedHoverArea = nil
        }
        guard !lockedHoverRect.isEmpty else { return }
        // `.activeAlways` because this app is never active, and
        // `.mouseEnteredAndExited` only — the region must not claim clicks. It
        // does not: `hitTest` still returns nil outside `activeRect`, so the
        // password field keeps every press made here.
        let area = NSTrackingArea(
            rect: lockedHoverRect,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["locked": true]
        )
        addTrackingArea(area)
        lockedHoverArea = area
    }

    var onDragEntered: (() -> Void)?
    var onTextDragEntered: (() -> Void)?
    var onDragExited: (() -> Void)?
    /// Where a drag in flight is, in this view's coordinates (AppKit's, origin
    /// at the bottom-left). The Shelf has two wells, Keep and AirDrop, and the
    /// one under the pointer is the one the drop takes (spec §8.3), so the
    /// controller needs every move, and the position of the release itself —
    /// raised just before `onDrop` and `onPromisedDrop`.
    var onDragMoved: ((CGPoint) -> Void)?
    var onDrop: (([URL]) -> Bool)?
    /// Plain text dragged from another app straight onto the notch to translate.
    var onTextDrop: ((String) -> Bool)?
    /// A drop that only promised its files (Mail, Photos, a browser) is about
    /// to be received. The files arrive later, through the inbox, so the target
    /// that was under the pointer has to be handed to it now.
    var onPromisedDrop: (() -> Bool)?
    /// Receives the files a drag only promised; owned by the session's stores,
    /// so it outlives this view. See `PromisedDropInbox`.
    var promises: PromisedDropInbox?

    private(set) var isReceivingDrag = false

    /// Where a drag has to be to count as aimed at the panel: the visible
    /// island, generously grown, rather than the whole window. The window is
    /// 700×444 and almost entirely transparent, so accepting anywhere inside
    /// it made a drag merely passing across the top of the screen open the
    /// panel and switch it to the shelf.
    var dropRect: CGRect = .zero

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        // File promises as well as concrete URLs (Mail, Photos, browsers), plus
        // plain text so selected text dragged onto the notch opens Translate.
        registerForDraggedTypes([.fileURL, .string] + NSFilePromiseReceiver.readableDraggedTypes.map {
            NSPasteboard.PasteboardType($0)
        })
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not supported") }

    /// The app never becomes active, so without this the first click on the
    /// panel would be spent activating instead of hitting the control.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // While a drag is in flight the whole window must stay a valid target,
        // otherwise AppKit drops us as the destination mid-animation.
        let hit = isReceivingDrag || activeRect.contains(point) || bubbleRect.contains(point)
        // Diagnostic, behind DI_GEOM=1 like the geometry trail: a click that
        // never reaches the panel leaves no other trace, so a dead spot on the
        // island — the physical cutout in particular, where the cursor itself
        // disappears — cannot be told apart from a gesture that fired and was
        // thrown away without knowing which layer ate it. Clicks are rare, so
        // logging every one costs nothing; a normal run never has the variable.
        if DebugTrail.geometry {
            DebugTrail.note(String(
                format: "CLICK pt=(%.1f,%.1f) active=(%.1f,%.1f,%.1f,%.1f) drag=%d hit=%d ignores=%d",
                point.x, point.y,
                activeRect.minX, activeRect.minY, activeRect.width, activeRect.height,
                isReceivingDrag ? 1 : 0, hit ? 1 : 0,
                (window?.ignoresMouseEvents ?? true) ? 1 : 0
            ))
        }
        guard hit else { return nil }
        return super.hitTest(point)
    }

    // MARK: - Cursor

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        refreshCursorArea()
    }

    /// The cursor shape comes from the topmost window claiming a region under
    /// the pointer. Claiming nothing does not mean "leave the cursor alone", it
    /// means the panel is invisible to that lookup and the window underneath
    /// gets to decide — an I-beam over a text editor, say. So claim exactly the
    /// part of the panel that takes events and pin it to the arrow.
    ///
    /// A cursor rect would not do: AppKit disables those for non-key windows,
    /// and this panel is never key. `.activeAlways` keeps the tracking area
    /// live regardless of that and of the app being inactive.
    private func refreshCursorArea() {
        if let cursorArea {
            removeTrackingArea(cursorArea)
            self.cursorArea = nil
        }
        if let bubbleCursorArea {
            removeTrackingArea(bubbleCursorArea)
            self.bubbleCursorArea = nil
        }
        if !bubbleRect.isEmpty {
            let area = NSTrackingArea(
                rect: bubbleRect,
                options: [.cursorUpdate, .mouseEnteredAndExited, .activeAlways],
                owner: self
            )
            addTrackingArea(area)
            bubbleCursorArea = area
        }
        for area in textAreas { removeTrackingArea(area) }
        textAreas = []
        guard !activeRect.isEmpty else { return }
        let area = NSTrackingArea(
            rect: activeRect,
            options: [.cursorUpdate, .mouseEnteredAndExited, .activeAlways],
            owner: self
        )
        addTrackingArea(area)
        cursorArea = area
        // One more per text field (owner decision 24: native beats taste, and
        // every Mac app shows an I-beam over a text field). Added after the
        // panel's own so it is the more specific claim where the two overlap;
        // clipped to the panel, so a field mid-slide never claims a point the
        // panel does not take.
        for rect in textRects {
            let clipped = rect.intersection(activeRect)
            guard !clipped.isNull, !clipped.isEmpty else { continue }
            let text = NSTrackingArea(
                rect: clipped,
                options: [.cursorUpdate, .mouseEnteredAndExited, .activeAlways],
                owner: self,
                userInfo: ["text": true]
            )
            addTrackingArea(text)
            textAreas.append(text)
        }
    }

    /// Text inputs inside the panel, in this view's coordinates, that take an
    /// I-beam. Reported by the Translate pane through the controller; empty on
    /// every other tab, and re-cut whenever it changes.
    var textRects: [CGRect] = [] {
        didSet {
            guard textRects != oldValue else { return }
            refreshCursorArea()
        }
    }

    private var textAreas: [NSTrackingArea] = []

    /// The shape for a pointer at `point`, or nil when the point is not the
    /// panel's to claim. Static so the rule is testable without a window.
    static func cursor(at point: CGPoint, active: CGRect, text: [CGRect]) -> NSCursor? {
        guard active.contains(point) else { return nil }
        return text.contains(where: { $0.contains(point) }) ? .iBeam : .arrow
    }

    /// SwiftUI reports a frame from the top-left of the hosting view, which
    /// fills this view; this view, like `activeRect`, counts from the bottom.
    static func textRect(fromTopLeft rect: CGRect, windowHeight: CGFloat) -> CGRect {
        guard !rect.isEmpty else { return .zero }
        return CGRect(x: rect.minX, y: windowHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    private func applyCursor(for event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        (Self.cursor(at: point, active: activeRect, text: textRects)
            ?? (bubbleRect.contains(point) ? NSCursor.arrow : nil))?.set()
    }

    override func cursorUpdate(with event: NSEvent) {
        applyCursor(for: event)
    }

    /// The pointer can already be inside a freshly installed area — entering is
    /// then the first notification we get, and no cursor update precedes it.
    override func mouseEntered(with event: NSEvent) {
        if event.trackingArea?.userInfo?["locked"] != nil {
            onLockedHover?(true)
            return
        }
        applyCursor(for: event)
    }

    /// Leaving takes the edge away again. Without this the island kept a lit
    /// outline for the rest of the lock after one pass of the cursor.
    ///
    /// Leaving a text field restores the arrow while the pointer is still on
    /// the panel: the panel's own area was entered long before and gets no
    /// second notification.
    override func mouseExited(with event: NSEvent) {
        if event.trackingArea?.userInfo?["locked"] != nil {
            onLockedHover?(false)
        } else if event.trackingArea?.userInfo?["text"] != nil {
            applyCursor(for: event)
        }
    }

    // MARK: - Drag destination

    enum DragPayloadKind: Equatable {
        case files
        case text
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let kind = offeredDragKind(of: sender), aimedAtPanel(sender) else { return [] }
        isReceivingDrag = true
        switch kind {
        case .files:
            onDragEntered?()
            onDragMoved?(convert(sender.draggingLocation, from: nil))
        case .text:
            onTextDragEntered?()
        }
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let kind = isReceivingDrag ? dragKind(of: sender) : offeredDragKind(of: sender) else { return [] }
        // Once the panel is open the whole window is a valid target — that is
        // what it opened for. Until then the drag has to be over the island
        // itself, so passing across the top of the screen on the way somewhere
        // else neither opens the panel nor claims the drop.
        guard isReceivingDrag || aimedAtPanel(sender) else { return [] }
        if !isReceivingDrag {
            isReceivingDrag = true
            switch kind {
            case .files: onDragEntered?()
            case .text: onTextDragEntered?()
            }
        }
        if kind == .files {
            onDragMoved?(convert(sender.draggingLocation, from: nil))
        }
        return .copy
    }

    /// Whether the pointer is over the part of the window that is actually the
    /// panel. `hitTest` is not consulted for drags, so the check has to be made
    /// here explicitly.
    private func aimedAtPanel(_ sender: NSDraggingInfo) -> Bool {
        guard !dropRect.isEmpty else { return true }
        return dropRect.contains(convert(sender.draggingLocation, from: nil))
    }

    /// Asked once per drag. `draggingUpdated` arrives on every move of the
    /// pointer, and periodically while it rests, and each call read the dragged
    /// items back off the drag pasteboard to learn an answer that cannot change
    /// within one drag. The sequence number is the drag session's own identity.
    private var dragKindAnswer: (sequence: Int, kind: DragPayloadKind?)?

    private func dragKind(of sender: NSDraggingInfo) -> DragPayloadKind? {
        if let known = dragKindAnswer, known.sequence == sender.draggingSequenceNumber {
            return known.kind
        }
        let kind = Self.dragPayload(
            carriesFiles: !urls(from: sender).isEmpty || !promiseReceivers(from: sender).isEmpty,
            carriesLink: sender.draggingPasteboard.availableType(from: [.URL]) != nil,
            string: sender.draggingPasteboard.string(forType: .string)
        )
        dragKindAnswer = (sender.draggingSequenceNumber, kind)
        return kind
    }

    /// The kind of a drag the panel is not receiving yet, or nil when it is not
    /// to be taken. Text is refused while the panel has the keyboard: the
    /// controller shows no Translate well then, yet the drop was still taken,
    /// and letting go of a dragged translation anywhere on the panel replaced
    /// the sentence being typed. A text field takes its own drags before this
    /// view is asked.
    private func offeredDragKind(of sender: NSDraggingInfo) -> DragPayloadKind? {
        Self.offered(dragKind(of: sender), panelIsTyping: window?.canBecomeKey ?? false)
    }

    nonisolated static func offered(_ kind: DragPayloadKind?, panelIsTyping: Bool) -> DragPayloadKind? {
        kind == .text && panelIsTyping ? nil : kind
    }

    /// What a drag brings, from what its pasteboard holds. Files first: a
    /// browser's picture carries its address as well.
    ///
    /// A link is neither. It carries its address, or its title, as a string,
    /// so it was offered for translation: the one thing a dragged link could
    /// do was put a web address in Translate over what was typed there.
    nonisolated static func dragPayload(carriesFiles: Bool, carriesLink: Bool, string: String?) -> DragPayloadKind? {
        if carriesFiles { return .files }
        guard !carriesLink, let text = normalizedDraggedText(string), !isOnlyLinks(text) else { return nil }
        return .text
    }

    /// Whether every word of `text` is an address. An address inside a
    /// sentence is still a sentence to translate.
    nonisolated static func isOnlyLinks(_ text: String) -> Bool {
        let words = text.split(whereSeparator: \.isWhitespace)
        return !words.isEmpty && words.allSatisfy(isLink)
    }

    /// A scheme with something after it, `mailto:` and `tel:`, or a bare
    /// `www.`. By hand rather than through `URL`, which reads "Note:this" as an
    /// address, and rather than a data detector, which reads a file name or a
    /// bare domain in a word list as one.
    private nonisolated static func isLink(_ word: Substring) -> Bool {
        let lowered = word.lowercased()
        for prefix in ["www.", "mailto:", "tel:"] where lowered.hasPrefix(prefix) {
            return lowered.count > prefix.count
        }
        guard let separator = lowered.range(of: "://"), separator.upperBound < lowered.endIndex else { return false }
        let scheme = lowered[..<separator.lowerBound]
        guard let first = scheme.first, first.isASCII, first.isLetter else { return false }
        return scheme.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "+-.".contains($0)) }
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        isReceivingDrag = false
        onDragExited?()
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        isReceivingDrag = false
        // The drag is over whatever became of it. Without this, a promise that
        // failed or was cancelled — the header is explicit that the reader is
        // still called, with an error — left `isDropTargeted` raised forever,
        // and that flag alone holds the panel open and refuses every collapse.
        onDragExited?()
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        dragKind(of: sender) != nil
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        isReceivingDrag = false
        // The release is a position too: the last move may have been a frame
        // ago, and a drop is decided by where the pointer *is*.
        let files = urls(from: sender)
        if !files.isEmpty {
            onDragMoved?(convert(sender.draggingLocation, from: nil))
            return onDrop?(files) ?? false
        }

        // Nothing concrete on the pasteboard, but the source promised files:
        // ask for them. They arrive asynchronously, so the drop is accepted
        // now and the shelf gains its cards as each one is written.
        let receivers = promiseReceivers(from: sender)
        if !receivers.isEmpty {
            onDragMoved?(convert(sender.draggingLocation, from: nil))
            let destination = AppPaths.dropInbox()
            guard let destination else { return false }
            // The destination is read now, at the release, and travels with this
            // drop's own receiver callbacks: a second drop made before this one's
            // files land must not change where they go (review 2026-10-15).
            let toAirDrop = onPromisedDrop?() ?? false
            let releasedAt = Date()
            // Not counted — coalesced.
            //
            // There is no reliable count to wait for: the reader is called once per
            // promised *file*, one receiver can carry several, and `fileNames` is
            // documented (and measured) to be empty until the promise has actually
            // been called in. Anything that decides up front how many callbacks to
            // expect therefore either delivers early and drops the rest, or waits
            // for arrivals that never come.
            //
            // So each file that lands is added to a pending batch and delivery is
            // pushed out a moment; a burst becomes one drop, a straggler an hour
            // later becomes its own. Nothing is ever discarded for arriving late.
            // Not the main queue: the reader call is wrapped in an
            // `NSFileCoordination` read, so it blocks until the source app has
            // finished writing — on the main thread that is the whole UI.
            let queue = OperationQueue()
            queue.qualityOfService = .userInitiated
            //
            // The reader holds the inbox, not this view. The view is rebuilt when a
            // display changes, and a transfer that outlives it (an iCloud original
            // still downloading) used to find nobody to hand the file to (G-025).
            guard let inbox = promises else { return false }
            for receiver in receivers {
                receiver.receivePromisedFiles(atDestination: destination, options: [:], operationQueue: queue) { url, error in
                    inbox.arrived(url: url, error: error, toAirDrop: toAirDrop, releasedAt: releasedAt)
                }
            }
            return true
        }

        if dragKind(of: sender) == .text, let text = draggedText(from: sender) {
            return onTextDrop?(text) ?? false
        }
        return false
    }

    /// Pure text normalization for dragged strings: whitespace-only drags are
    /// ignored so accidental selections never hijack the notch.
    nonisolated static func normalizedDraggedText(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private func draggedText(from sender: NSDraggingInfo) -> String? {
        Self.normalizedDraggedText(sender.draggingPasteboard.string(forType: .string))
    }

    private func urls(from sender: NSDraggingInfo) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        return sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
    }

    private func promiseReceivers(from sender: NSDraggingInfo) -> [NSFilePromiseReceiver] {
        sender.draggingPasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self], options: nil)
            as? [NSFilePromiseReceiver] ?? []
    }
}
