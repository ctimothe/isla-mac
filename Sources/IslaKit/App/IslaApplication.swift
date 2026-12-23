import AppKit
import ObjectiveC

public enum IslaApplication {
    /// Always, and with nothing to switch it.
    ///
    /// There is no Dock icon, no status-bar item and no window: the island at
    /// the notch is the whole app, and its Settings tab carries Open Panel,
    /// About and Quit. A `.regular` policy would put an icon in the Dock for an
    /// app with no window to show, and a status item would be a second front
    /// door to what the panel already does.
    static let activationPolicy: NSApplication.ActivationPolicy = .accessory

    /// For the length of the run: it holds the observers and the 30 s clock.
    @MainActor private static var health: UpdateHealth?

    @MainActor public static func run() {
        // The shell that watches a new version runs the previous one's binary
        // like this, to put it back (`UpdateRollback`). Before `NSApplication`,
        // so it is never an app: it does that one thing and ends.
        if let status = UpdateRollback.exitStatus(forArguments: CommandLine.arguments) { exit(status) }
        // Before AppKit and everything of ours, so that a version that dies in
        // its own launch has at least said which process it was.
        health = UpdateHealth(
            installed: Bundle.main.bundleURL, processID: ProcessInfo.processInfo.processIdentifier,
            version: ProductIdentity.version, defaults: .standard
        )
        let app = NSApplication.shared
        health?.watch()
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(activationPolicy)
        objc_setAssociatedObject(app, "isla.delegate", delegate, .OBJC_ASSOCIATION_RETAIN)
        app.run()
    }
}
