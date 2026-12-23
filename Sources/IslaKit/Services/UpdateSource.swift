import Foundation

/// Where Update Now takes its releases from.
///
/// GitHub, for everyone. Two local folders stand in for it, and both are read
/// through the same rules the rehearsal introduced (`UpdateCheck.trustedAsset`,
/// `UpdateCheck.isRehearsalFile`): a `release.json` shaped like GitHub's answer,
/// and `file://` assets that must be that folder's own files. What may be
/// *installed* does not change with the source — the Ed25519 signature against
/// the key in the app, the validator, the atomic swap and the relaunch are the
/// ones a GitHub release goes through.
///
/// - **A rehearsal** (`DI_UPDATE_REHEARSAL`, read by `DebugTrail`): one launch's
///   worth, by hand, to try an update on a real Mac (`Scripts/rehearse-update.sh`).
/// - **The local feed** (the `updates.localFeed` setting): the owner's own Mac,
///   following every change as it is made. The owner asked on 2026-10-19 that
///   new work reach the running app through Isla's own update rather than a
///   reinstall each time; `Scripts/publish-dev-update.sh` signs each build into
///   the folder, and the island offers it (plan 2026-10-19).
///
/// The setting grants nothing a process could not already take: whoever can
/// write Isla's defaults runs as the user who owns `/Applications/Isla.app`,
/// and could replace the app itself. What the folder rule adds is that no
/// *other* account can fill the feed — it must be the user's own directory,
/// writable by nobody else — so the feed is only ever what the user put there,
/// and the signature still decides whether any of it installs.
///
/// Only a build that carries the feed's key follows it at all. A public release
/// has none, so nothing in the folder could ever install there, and following
/// it anyway only stopped the real updates: the setting outlives the build that
/// needed it, and a Mac that went back to a release never heard of another
/// (system design review, 2026-12-23).
enum UpdateSource: Equatable, Sendable {
    case github
    case rehearsal(URL)
    case localFeed(URL)

    /// The folder releases are read from, or nil for GitHub.
    var folder: URL? {
        switch self {
        case .github: return nil
        case .rehearsal(let folder), .localFeed(let folder): return folder
        }
    }

    /// The setting that turns the local feed on: an absolute path. Spelled in
    /// this file and nowhere else; everything else asks `current`.
    static let localFeedKey = "updates.localFeed"

    /// This run's source, decided once, at first use: the rehearsal variable,
    /// else the setting, else GitHub. Like the variable, the setting is read
    /// once — a feed turned on or off takes effect at the next launch, which an
    /// update's own relaunch is.
    static let current: UpdateSource = decided.source

    /// Why the setting was passed over at this launch, or nil when it was not
    /// set or was followed. For the log and Copy Diagnostics.
    static var ignoredFeed: IgnoredFeed? { decided.ignored }

    private static let decided: (source: UpdateSource, ignored: IgnoredFeed?) = {
        let setting = UserDefaults.standard.string(forKey: localFeedKey)
        let devKey = UpdateSignature.bundledDevPublicKey
        let source = resolve(rehearsal: DebugTrail.updateRehearsal, setting: setting, devKey: devKey)
        let ignored = whyIgnored(setting: setting, source: source, devKey: devKey)
        switch ignored {
        case .noKey:
            Log.updates.notice("updates.localFeed is set, but this build has no key for it, so updates come from GitHub")
        case .unsafeFolder:
            Log.updates.error("updates.localFeed is not a folder only this user can write, so updates come from GitHub")
        case nil:
            break
        }
        return (source, ignored)
    }()

    /// A local feed that is set and not followed.
    enum IgnoredFeed: Equatable, Sendable {
        /// The build carries no usable feed key, as no public release does.
        case noKey
        /// Not a folder that is the user's own and no one else's to write.
        case unsafeFolder
    }

    /// Which source a launch with these inputs follows. Pure apart from the
    /// file system, and the owner is asked through `owner` so a test can play
    /// another account.
    nonisolated static func resolve(
        rehearsal: URL?, setting: String?, devKey: String?,
        owner: (URL) -> UInt32? = UpdateInstaller.ownerID, user: UInt32 = getuid()
    ) -> UpdateSource {
        if let rehearsal { return .rehearsal(rehearsal) }
        guard UpdateSignature.isUsablePublicKey(devKey) else { return .github }
        if let feed = localFeedFolder(setting, owner: owner, user: user) { return .localFeed(feed) }
        return .github
    }

    /// Why a launch that resolved to `source` is not on the feed `setting`
    /// names. A rehearsal wins over the setting by design, which is not the
    /// setting being refused.
    nonisolated static func whyIgnored(setting: String?, source: UpdateSource, devKey: String?) -> IgnoredFeed? {
        guard let setting, !setting.isEmpty, case .github = source else { return nil }
        return UpdateSignature.isUsablePublicKey(devKey) ? .unsafeFolder : .noKey
    }

    /// The source as Copy Diagnostics names it. Never the folder's path, which
    /// carries the user's name.
    nonisolated func reportName(ignored: IgnoredFeed?) -> String {
        switch self {
        case .rehearsal: return "a rehearsal folder on this Mac"
        case .localFeed: return "the local feed, a folder on this Mac"
        case .github:
            switch ignored {
            case nil: return "GitHub"
            case .noKey: return "GitHub (a local feed is set, but this build has no key for it)"
            case .unsafeFolder: return "GitHub (a local feed is set, but others can write its folder or it is not one)"
            }
        }
    }

    /// The setting's folder, links resolved, when it is one the local feed may
    /// be: an absolute path to a directory the current user owns and nobody
    /// else may write (no group or other write bit — a sticky world-writable
    /// folder is still everybody's to fill), inside folders nobody else could
    /// rename it out of. Anything else is nil.
    nonisolated static func localFeedFolder(
        _ setting: String?, owner: (URL) -> UInt32? = UpdateInstaller.ownerID, user: UInt32 = getuid()
    ) -> URL? {
        guard let setting, setting.hasPrefix("/") else { return nil }
        let url = URL(fileURLWithPath: setting, isDirectory: true).resolvingSymlinksInPath()
        var info = stat()
        guard lstat(url.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR else { return nil }
        guard owner(url) == user else { return nil }
        guard info.st_mode & (S_IWGRP | S_IWOTH) == 0, !accessEntriesOpen(url, user: user) else { return nil }
        guard ancestorsHold(url, user: user) else { return nil }
        return url
    }

    /// Whether an access-control entry on `url` allows anyone but `user` to
    /// change it or what is in it — the write bits' rule, for what the mode
    /// does not show (review, 2026-10-19). Deny entries open nothing: a home
    /// folder carries "everyone deny delete". An entry that cannot be read is
    /// taken as open; a folder with no entries is not.
    nonisolated static func accessEntriesOpen(_ url: URL, user: UInt32) -> Bool {
        guard let acl = acl_get_file(url.path, ACL_TYPE_EXTENDED) else { return false }
        defer { acl_free(UnsafeMutableRawPointer(acl)) }
        let writes: [acl_perm_t] = [
            ACL_ADD_FILE, ACL_ADD_SUBDIRECTORY, ACL_DELETE_CHILD, ACL_DELETE, ACL_WRITE_DATA, ACL_APPEND_DATA,
            ACL_WRITE_ATTRIBUTES, ACL_WRITE_EXTATTRIBUTES, ACL_WRITE_SECURITY, ACL_CHANGE_OWNER,
        ]
        var which = Int32(ACL_FIRST_ENTRY.rawValue)
        var entry: acl_entry_t?
        while acl_get_entry(acl, which, &entry) == 0, let current = entry {
            which = Int32(ACL_NEXT_ENTRY.rawValue)
            var tag = ACL_UNDEFINED_TAG
            guard acl_get_tag_type(current, &tag) == 0 else { return true }
            guard tag == ACL_EXTENDED_ALLOW else { continue }
            var permissions: acl_permset_t?
            guard acl_get_permset(current, &permissions) == 0, let permissions else { return true }
            guard writes.contains(where: { acl_get_perm_np(permissions, $0) == 1 }) else { continue }
            // Whose entry: the user's own is theirs.
            guard let qualifier = acl_get_qualifier(current) else { return true }
            defer { acl_free(qualifier) }
            if userID(of: qualifier) == user { continue }
            return true
        }
        return false
    }

    /// The user an entry's qualifier names, or nil for a group, someone this
    /// Mac cannot resolve, or no resolver. `mbr_uuid_to_id` is libSystem's
    /// but `membership.h` is not in Swift's Darwin module, so it is looked up
    /// by name, as the lock path looks up SkyLight; without it every allow
    /// entry counts as open.
    nonisolated private static func userID(of qualifier: UnsafeMutableRawPointer) -> UInt32? {
        typealias UUIDToID = @convention(c) (UnsafeRawPointer, UnsafeMutablePointer<id_t>, UnsafeMutablePointer<Int32>) -> Int32
        // RTLD_DEFAULT: every image already loaded.
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "mbr_uuid_to_id") else { return nil }
        let resolve = unsafeBitCast(symbol, to: UUIDToID.self)
        var id = id_t()
        var kind: Int32 = -1
        // ID_TYPE_UID is 0 in membership.h.
        guard resolve(UnsafeRawPointer(qualifier), &id, &kind) == 0, kind == 0 else { return nil }
        return id
    }

    /// Whether every folder above `url` is root's or `user`'s, and writable by
    /// others — by its mode or an access entry — only when sticky. A feed of the user's own inside a folder
    /// others can write could be renamed away and a folder of theirs put in
    /// its place (review, 2026-10-19); the sticky bit is what keeps that from
    /// happening in /tmp. Followed with `stat`, not `lstat`: Foundation spells
    /// a resolved path under /private as /var or /tmp, which are links to it.
    nonisolated private static func ancestorsHold(_ url: URL, user: UInt32) -> Bool {
        var folder = url.deletingLastPathComponent()
        while true {
            var info = stat()
            guard stat(folder.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR,
                  info.st_uid == 0 || info.st_uid == user
            else { return false }
            if info.st_mode & (S_IWGRP | S_IWOTH) != 0, info.st_mode & S_ISVTX == 0 { return false }
            if accessEntriesOpen(folder, user: user) { return false }
            if folder.path == "/" { return true }
            folder = folder.deletingLastPathComponent()
        }
    }

    /// Whether this source may still be read. GitHub and a rehearsal, always.
    /// The local feed is judged at launch and again before every read — by
    /// the check and by the download — so a folder that has since become
    /// writable by others, or been swapped for a link elsewhere, is read no
    /// more; the signature would refuse what was put there, but a feed nobody
    /// else can fill is the rule, not the hope.
    nonisolated func stillHolds(owner: (URL) -> UInt32? = UpdateInstaller.ownerID, user: UInt32 = getuid()) -> Bool {
        guard case .localFeed(let folder) = self else { return true }
        return Self.localFeedFolder(folder.path, owner: owner, user: user) == folder
    }
}
