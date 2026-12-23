import CryptoKit
import Foundation

/// Whether a downloaded disk image is the one Isla's release script signed.
///
/// Update Now has no Apple identity to check a download against, so the
/// release carries an Ed25519 signature of its own over the whole `.dmg` file
/// (`Scripts/update-signing.swift`, one base64 line beside the image) and the
/// public half of the key is in the app's Info.plist as `IslaUpdatePublicKey`.
/// This is the gate: a disk image is mounted only after it passes, because
/// mounting is attack surface, and what is checked here is the bytes on disk
/// that will be mounted, not an earlier stream of them.
///
/// Everything it is given comes from outside — the file, the signature, the
/// key — so any malformed input is "not valid", never a crash.
enum UpdateSignature {
    /// The public key this build trusts, as base64 of its 32 raw bytes, or nil
    /// for a build made without one (`Resources/update-public-key.txt`).
    nonisolated static var bundledPublicKey: String? {
        Bundle.main.infoDictionary?["IslaUpdatePublicKey"] as? String
    }

    /// The public half of the backup update key, as base64 of its 32 raw bytes,
    /// or "" while there is none.
    ///
    /// Every copy used to trust one key and nothing else: lose its private half
    /// and every user updates by hand, leak it and no release can take it back
    /// (review, 2026-12-23). A build that also carries the public half of a
    /// second key, whose private half is kept offline, accepts a release signed
    /// with either. The owner makes that key with
    /// `Scripts/make-update-key.sh --backup` and pastes the line it prints here;
    /// the script looks for this line, still empty, before it makes one. While
    /// it is empty the key above is the only one trusted.
    ///
    /// Never the local feed's key: every download would then install dev
    /// builds. `UpdateSignatureBackupTests` compares this with both committed
    /// keys, and `release.sh` runs the tests before it builds.
    nonisolated static let backupPublicKey = ""

    /// The local feed's key (`IslaDevUpdatePublicKey`, from
    /// `Resources/update-dev-public-key.txt`), or nil for a build made without
    /// one.
    nonisolated static var bundledDevPublicKey: String? {
        Bundle.main.infoDictionary?["IslaDevUpdatePublicKey"] as? String
    }

    /// The key an update from `source` must be signed with. The local feed
    /// has a key of its own: `Scripts/publish-dev-update.sh` signs a build
    /// after every change, and on the release key that was a read of the one
    /// secret every installed Isla trusts, many times a day, for builds no one
    /// else should ever be able to install (review, 2026-10-19). With its own
    /// key a dev build's signature is worth nothing outside the feed, and the
    /// feed never falls back to the release key — a build without the dev key
    /// offers only the page there. GitHub and a rehearsal
    /// (`Scripts/rehearse-update.sh`) keep the release key.
    nonisolated static func trustedKey(for source: UpdateSource, release: String?, dev: String?) -> String? {
        switch source {
        case .github, .rehearsal: return release
        case .localFeed: return dev
        }
    }

    /// The backup key an update from `source` may be signed with instead of
    /// `trustedKey`'s, or nil when there is none to trust.
    ///
    /// Only beside a usable release key, so a build made without one still
    /// offers only the download page, and never on the local feed, which trusts
    /// its own key alone. An entry that is empty or malformed, repeats the
    /// release key or is the feed's key is no backup. Keys are compared as
    /// bytes, because one key can be written as base64 in more than one way.
    nonisolated static func trustedBackupKey(
        for source: UpdateSource, release: String?, dev: String?, backup: String = UpdateSignature.backupPublicKey
    ) -> String? {
        switch source {
        case .github, .rehearsal: break
        case .localFeed: return nil
        }
        guard let releaseBytes = keyBytes(release), let backupBytes = keyBytes(backup),
              backupBytes != releaseBytes, backupBytes != keyBytes(dev),
              // A placeholder of zeros is 32 bytes and a point CryptoKit may
              // take, but a low-order one: a signature for it can be made
              // without any private key. A real key never repeats itself so.
              Set(backupBytes).count >= 8
        else { return nil }
        return backup
    }

    /// Whether `key` is the base64 of 32 bytes, which is all an Ed25519 public
    /// key is. A build whose key is anything else cannot verify an update and
    /// so does not offer to install one.
    nonisolated static func isUsablePublicKey(_ key: String?) -> Bool {
        keyBytes(key) != nil
    }

    /// The 32 raw bytes of a public key, or nil for anything that is not one.
    private nonisolated static func keyBytes(_ key: String?) -> Data? {
        guard let key, let data = Data(base64Encoded: key.trimmingCharacters(in: .whitespacesAndNewlines)),
              data.count == 32, (try? Curve25519.Signing.PublicKey(rawRepresentation: data)) != nil
        else { return nil }
        return data
    }

    /// Whether `signatureBase64` (64 bytes, as the script prints it) is a valid
    /// signature of the file at `fileURL` by `publicKeyBase64`, or by
    /// `backupKeyBase64` where the build carries one (`trustedBackupKey`). The
    /// first key must be usable: a backup never stands in for a missing one,
    /// and a backup that is not a key verifies nothing.
    ///
    /// The file is read into memory, not mapped. A mapped file that is truncated
    /// while it is being read raises SIGBUS, which no `catch` can answer and
    /// which would take Isla down; a read of a file that changes simply gets
    /// different bytes, and the check fails. The image is capped at 100 MB
    /// (`UpdateCheck.AssetKind.sizeLimit`), so the copy in memory is bounded;
    /// today's is under five.
    nonisolated static func isValid(signatureBase64: String, publicKeyBase64: String, backupKeyBase64: String? = nil, fileURL: URL) -> Bool {
        guard signatureBase64.utf8.count < 1024,
              let signature = Data(base64Encoded: signatureBase64.trimmingCharacters(in: .whitespacesAndNewlines)),
              signature.count == 64,
              let releaseBytes = keyBytes(publicKeyBase64),
              let isDirectory = try? fileURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory, !isDirectory,
              let file = try? Data(contentsOf: fileURL)
        else { return false }
        // One read for both keys: what is judged is the same bytes either way.
        return [releaseBytes, keyBytes(backupKeyBase64)].contains { bytes in
            guard let bytes, let key = try? Curve25519.Signing.PublicKey(rawRepresentation: bytes) else { return false }
            return key.isValidSignature(signature, for: file)
        }
    }
}
