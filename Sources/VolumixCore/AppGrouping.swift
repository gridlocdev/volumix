import Foundation

/// One Core Audio process object: a process that has opened an audio client.
public struct AudioProcess: Equatable, Sendable {
    public var objectID: UInt32
    public var pid: Int32
    public var bundleID: String?
    public var isPlaying: Bool

    public init(objectID: UInt32, pid: Int32, bundleID: String?, isPlaying: Bool) {
        self.objectID = objectID
        self.pid = pid
        self.bundleID = bundleID
        self.isPlaying = isPlaying
    }
}

/// The user-facing app a process belongs to (Chrome for a Chrome helper, Safari for WebKit content).
public struct AppOwner: Hashable, Sendable {
    public var bundleID: String
    public var name: String
    public var pid: Int32

    public init(bundleID: String, name: String, pid: Int32) {
        self.bundleID = bundleID
        self.name = name
        self.pid = pid
    }
}

/// One row in the mixer: an app and every audio process it owns.
public struct AudioApp: Identifiable, Equatable, Sendable {
    public var id: String { owner.bundleID }
    public var owner: AppOwner
    /// Sorted, so two snapshots of the same processes compare equal.
    public var processObjectIDs: [UInt32]
    public var isPlaying: Bool

    public init(owner: AppOwner, processObjectIDs: [UInt32], isPlaying: Bool) {
        self.owner = owner
        self.processObjectIDs = processObjectIDs
        self.isPlaying = isPlaying
    }
}

/// Groups processes under their owning app. Processes with no owner (system daemons) are dropped.
/// The result is sorted by name so rows don't jump around while audio starts and stops.
public func groupProcesses(_ processes: [AudioProcess], owner: (AudioProcess) -> AppOwner?) -> [AudioApp] {
    var byID: [String: AudioApp] = [:]
    for process in processes {
        guard let appOwner = owner(process) else { continue }
        var app = byID[appOwner.bundleID] ?? AudioApp(owner: appOwner, processObjectIDs: [], isPlaying: false)
        app.processObjectIDs.append(process.objectID)
        app.isPlaying = app.isPlaying || process.isPlaying
        byID[appOwner.bundleID] = app
    }
    return byID.values
        .map { app in
            var sorted = app
            sorted.processObjectIDs.sort()
            return sorted
        }
        .sorted {
            let order = $0.owner.name.localizedCaseInsensitiveCompare($1.owner.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
}

/// Fallback owner lookup by bundle ID: `com.google.Chrome.helper.renderer` belongs to `com.google.Chrome`.
/// Returns the longest candidate that is a dotted prefix of `bundleID` (or equal to it).
public func ownerBundleID(for bundleID: String, among candidates: some Sequence<String>) -> String? {
    candidates
        .filter { bundleID == $0 || bundleID.hasPrefix($0 + ".") }
        .max { $0.count < $1.count }
}
