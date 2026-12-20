/// One app's volume setting, as the user sees it.
public struct AppVolume: Codable, Equatable, Sendable {
    /// Slider position, 0...2. 1 (the notch in the middle) means "leave this app alone"; above 1 boosts.
    public var level: Double
    public var isMuted: Bool

    public init(level: Double = 1, isMuted: Bool = false) {
        self.level = Self.clamp(level)
        self.isMuted = isMuted
    }

    public static let range: ClosedRange<Double> = 0...2

    /// Levels this close to 100% count as 100%, so the app plays untouched without a tap.
    static let fullThreshold = 0.005

    /// How close to 100% a dragged slider snaps onto the notch.
    public static let notchSnap = 0.04

    public static func clamp(_ level: Double) -> Double { min(max(level, range.lowerBound), range.upperBound) }

    /// A dragged slider position, pulled onto 100% when it lands near the notch.
    public static func snapped(_ level: Double) -> Double {
        let level = clamp(level)
        return abs(level - 1) < notchSnap ? 1 : level
    }

    private var isFull: Bool { abs(level - 1) < Self.fullThreshold }

    /// True when the app plays untouched and needs no tap.
    public var isDefault: Bool { !isMuted && isFull }

    /// Linear sample multiplier. The slider is squared so it is even in decibels around the notch:
    /// 0.5 → 0.25 (about -12 dB, which sounds roughly half as loud) and 2 → 4 (about +12 dB).
    public var gain: Float {
        if isMuted { return 0 }
        if isFull { return 1 }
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
