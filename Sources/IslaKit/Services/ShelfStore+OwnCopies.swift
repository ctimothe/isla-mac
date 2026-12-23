import Foundation

/// Cards whose file is a copy Isla made. A drag from Mail, Photos or a browser
/// has no file of its own, so Isla keeps the one the source writes in its
/// `Dropped` folder (`AppPaths.dropInbox`), and once no card points at it the
/// copy goes to the Trash at a later launch (`AppPaths.pruneDropInbox`). The
/// Shelf said of every card that its file is untouched, which is true of a
/// person's own files and not of these.
extension ShelfStore {
    /// Whether any card on the Shelf is such a copy.
    var holdsOwnCopies: Bool { items.contains { isOwnCopy($0.url) } }

    func isOwnCopy(_ url: URL) -> Bool {
        AppPaths.dropFolder(containing: url, root: ownCopiesRoot) != nil
    }

    /// What the footer says of the cards the limit pushed off.
    func evictionNotice(for trimmed: [ShelfItem]) -> Notice {
        trimmed.contains { isOwnCopy($0.url) } ? .evictedCopies(trimmed.count) : .evicted(trimmed.count)
    }
}
