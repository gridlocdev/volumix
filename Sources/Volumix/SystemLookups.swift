import AppKit
import Darwin
import VolumixCore

/// Finds the user-facing app that owns an audio process.
@MainActor
enum ProcessOwners {
    /// libsystem's responsibility SPI: maps a helper (Chrome renderer, WebKit content process) to
    /// the app that launched it. Used by Activity Monitor; not public API, so it's looked up at runtime.
    private typealias ResponsibleFn = @convention(c) (pid_t) -> pid_t
    private static let responsibleFn: ResponsibleFn? = {
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        guard let symbol = dlsym(rtldDefault, "responsibility_get_pid_responsible_for_pid") else { return nil }
        return unsafeBitCast(symbol, to: ResponsibleFn.self)
    }()

    static func owner(of process: AudioProcess) -> AppOwner? {
        if let fn = responsibleFn {
            let responsible = fn(process.pid)
            if responsible > 0, let app = userApp(pid: responsible) { return app }
        }
        if let app = userApp(pid: process.pid) { return app }
        guard let bundleID = process.bundleID else { return nil }
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy != .prohibited }
        guard let match = ownerBundleID(for: bundleID, among: running.compactMap(\.bundleIdentifier)),
            let app = running.first(where: { $0.bundleIdentifier == match })
        else { return nil }
        return owner(app)
    }

    static func icon(pid: pid_t) -> NSImage? {
        NSRunningApplication(processIdentifier: pid)?.icon
    }

    /// A regular or menu bar app; background daemons have the `.prohibited` policy and are skipped.
    private static func userApp(pid: pid_t) -> AppOwner? {
        guard let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy != .prohibited else {
            return nil
        }
        return owner(app)
    }

    private static func owner(_ app: NSRunningApplication) -> AppOwner? {
        guard let bundleID = app.bundleIdentifier else { return nil }
        return AppOwner(bundleID: bundleID, name: app.localizedName ?? bundleID, pid: app.processIdentifier)
    }
}

/// The "System Audio Recording" privacy permission that process taps need.
/// Checked through TCC's SPI so Volumix can ask before tapping, instead of muting an app into
/// silence when the permission is missing.
@MainActor
enum AudioCapturePermission {
    enum Status { case authorized, denied, unknown }

    private static let service = "kTCCServiceAudioCapture" as CFString
    private typealias PreflightFn = @convention(c) (CFString, CFDictionary?) -> Int
    private typealias RequestFn = @convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void

    private static let tcc = dlopen("/System/Library/PrivateFrameworks/TCC.framework/Versions/A/TCC", RTLD_NOW)

    static var status: Status {
        guard let symbol = dlsym(tcc, "TCCAccessPreflight") else { return .unknown }
        switch unsafeBitCast(symbol, to: PreflightFn.self)(service, nil) {
        case 0: return .authorized
        case 1: return .denied
        default: return .unknown
        }
    }

    /// Shows the system prompt if the user hasn't answered yet. `done` runs on the main actor.
    static func request(_ done: @escaping @MainActor (Bool) -> Void) {
        guard let symbol = dlsym(tcc, "TCCAccessRequest") else {
            done(true)
            return
        }
        unsafeBitCast(symbol, to: RequestFn.self)(service, nil) { granted in
            DispatchQueue.main.async { done(granted) }
        }
    }

    static func openSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")!
        NSWorkspace.shared.open(url)
    }
}
