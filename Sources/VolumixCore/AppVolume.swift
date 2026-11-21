/// One app's volume setting, as the user sees it.
public struct AppVolume: Codable, Equatable, Sendable {
    /// Slider position, 0...1. 1 means "leave this app alone".
    public var level: Double
    public var isMuted: Bool

    public init(level: Double = 1, isMuted: Bool = false) {
        self.level = min(max(level, 0), 1)
        self.isMuted = isMuted
    }

    /// Levels this close to full count as full, so a slider dragged to the end stops tapping the app.
    static let fullThreshold = 0.995

    /// True when the app plays untouched and needs no tap.
    public var isDefault: Bool { !isMuted && level >= Self.fullThreshold }

    /// Linear sample multiplier. The slider is squared so its middle sounds like "about half as loud"
    /// (0.5 → 0.25, about -12 dB) instead of barely quieter.
    public var gain: Float {
        if isMuted { return 0 }
        if level >= Self.fullThreshold { return 1 }
        return Float(level * level)
    }
}

/// Saved volumes, keyed by the owning app's bundle ID. Apps at full volume are not stored.
public struct VolumeSettings: Codable, Equatable, Sendable {
    public private(set) var apps: [String: AppVolume] = [:]

    public init(apps: [String: AppVolume] = [:]) {
        self.apps = apps.filter { !$0.value.isDefault }
    }

    public subscript(bundleID: String) -> AppVolume {
        get { apps[bundleID] ?? AppVolume() }
        set { apps[bundleID] = newValue.isDefault ? nil : newValue }
    }
}
