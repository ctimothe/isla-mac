import Foundation

/// How the last Update Now ended: what Diagnostics shows when somebody writes
/// that an update "did not work".
///
/// Failures used to reach the card as one of a few general sentences and the
/// log, which nobody still has a day later. One record is enough, so one is
/// kept, and nothing in it names the person or the Mac: `detail` is a short
/// reason (`invalidUpdate: buildNotNewer`), never a path.
struct UpdateRecord: Codable, Equatable {
    var date: Date
    var fromVersion: String
    var toVersion: String
    /// One of `UpdateHistory`'s outcomes. A string, so a record written by a
    /// newer Isla still reads after going back to an older one.
    var outcome: String
    var detail: String
}

enum UpdateHistory {
    static let key = "updates.lastResult"

    /// The new copy is in the installed app's place and has not yet run long
    /// enough to be believed.
    static let installed = "installed"
    /// The new copy ran long enough, or was quit cleanly.
    static let healthy = "healthy"
    /// Nothing was replaced.
    static let failed = "failed"
    /// The new copy died after launching and the previous one was put back.
    static let rolledBack = "rolledBack"
    /// The new copy died after launching and the previous one could not be put
    /// back.
    static let rollbackFailed = "rollbackFailed"

    static let maxDetailLength = 200

    static func last(in defaults: UserDefaults) -> UpdateRecord? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(UpdateRecord.self, from: data)
    }

    static func record(_ record: UpdateRecord, in defaults: UserDefaults) {
        var record = record
        record.detail = String(record.detail.prefix(maxDetailLength))
        guard let data = try? JSONEncoder().encode(record) else { return }
        defaults.set(data, forKey: key)
    }
}
