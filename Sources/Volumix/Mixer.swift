import AppKit
import CoreAudio
import VolumixCore
import Observation

/// The app's state: which apps use audio, their volumes, and one tap per app that isn't at 100%.
@MainActor
@Observable
final class Mixer {
    private static let settingsKey = "volumes"

    private(set) var apps: [AudioApp] = []
    private(set) var outputDevice: OutputDevice?
    /// A message for the menu when something stops Volumix from working.
    private(set) var problem: String?
    private(set) var permissionDenied = false

    private(set) var settings: VolumeSettings {
        didSet { if !isSample { save() } }
    }

    @ObservationIgnored private var taps: [String: AppTap] = [:]
    @ObservationIgnored private var icons: [String: NSImage] = [:]
    @ObservationIgnored private let systemListeners = PropertyListeners()
    @ObservationIgnored private let deviceListeners = PropertyListeners()
    @ObservationIgnored private let processListeners = PropertyListeners()
    @ObservationIgnored private var listenedProcesses: Set<AudioObjectID> = []
    @ObservationIgnored private var refreshQueued = false
    @ObservationIgnored private var permissionRequested = false
    @ObservationIgnored private var permissionGranted = false
    @ObservationIgnored private let ownPID = ProcessInfo.processInfo.processIdentifier
    @ObservationIgnored private var isSample = false

    init() {
        settings = Self.loadSettings()
        systemListeners.add(AudioObjects.system, kAudioHardwarePropertyProcessObjectList) { [weak self] in
            self?.queueRefresh()
        }
        systemListeners.add(AudioObjects.system, kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in
            self?.outputChanged()
        }
        refresh()
        watchOutputDevice()
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.removeAllTaps() }
        }
    }

    /// A mixer with fixed sample data that never touches Core Audio. Used to render the README
    /// screenshot (`Volumix --screenshot`); moving its sliders changes nothing outside it.
    init(sampleApps: [AudioApp], settings: VolumeSettings, outputDevice: OutputDevice, icons: [String: NSImage]) {
        isSample = true
        self.settings = settings
        self.apps = sampleApps
        self.outputDevice = outputDevice
        self.icons = icons
    }

    // MARK: User actions

    func volume(for app: AudioApp) -> AppVolume { settings[app.id] }

    func setLevel(_ level: Double, for app: AudioApp) {
        var volume = settings[app.id]
        volume.level = AppVolume.snapped(level)
        if volume.level > 0 { volume.isMuted = false }
        settings[app.id] = volume
        reconcileTaps()
    }

    func toggleMute(for app: AudioApp) {
        var volume = settings[app.id]
        volume.isMuted.toggle()
        settings[app.id] = volume
        reconcileTaps()
    }

    func resetAll() {
        settings = VolumeSettings()
        reconcileTaps()
    }

    func icon(for app: AudioApp) -> NSImage? {
        if let cached = icons[app.id] { return cached }
        let icon = ProcessOwners.icon(pid: app.owner.pid)
        icons[app.id] = icon
        return icon
    }

    // MARK: Refresh

    /// Coalesces bursts of Core Audio notifications into one refresh.
    private func queueRefresh() {
        guard !refreshQueued else { return }
        refreshQueued = true
        DispatchQueue.main.async { [weak self] in
            self?.refreshQueued = false
            self?.refresh()
        }
    }

    private func refresh() {
        let objectIDs = AudioObjects.processObjectIDs()
        watchProcesses(objectIDs)
        let processes: [AudioProcess] = objectIDs.compactMap { id in
            guard let pid = AudioObjects.pid(of: id), pid != ownPID else { return nil }
            return AudioProcess(
                objectID: id, pid: pid,
                bundleID: AudioObjects.string(id, kAudioProcessPropertyBundleID),
                isPlaying: AudioObjects.isRunningOutput(id))
        }
        let grouped = groupProcesses(processes, owner: ProcessOwners.owner(of:))
        if grouped != apps { apps = grouped }
        let device = OutputDevice.current()
        if device != outputDevice { outputDevice = device }
        reconcileTaps()
    }

    /// Listens for "started/stopped playing" on the current set of processes.
    private func watchProcesses(_ objectIDs: [AudioObjectID]) {
        let current = Set(objectIDs)
        for id in listenedProcesses.subtracting(current) { processListeners.remove(from: id) }
        for id in current.subtracting(listenedProcesses) {
            processListeners.add(id, kAudioProcessPropertyIsRunningOutput) { [weak self] in self?.queueRefresh() }
        }
        listenedProcesses = current
    }

    /// Sample-rate and stream changes on the output device invalidate every tap's aggregate device.
    private func watchOutputDevice() {
        deviceListeners.removeAll()
        guard let id = AudioObjects.defaultOutputDevice() else { return }
        for selector in [kAudioDevicePropertyNominalSampleRate, kAudioDevicePropertyStreamConfiguration] {
            deviceListeners.add(id, selector) { [weak self] in self?.outputChanged() }
        }
    }

    private func outputChanged() {
        removeAllTaps()
        watchOutputDevice()
        refresh()
    }

    // MARK: Taps

    private func reconcileTaps() {
        guard !isSample else { return }
        guard let device = outputDevice else {
            removeAllTaps()
            return
        }
        let wanted = apps.filter { !settings[$0.id].isDefault }
        for id in taps.keys where !wanted.contains(where: { $0.id == id }) {
            taps.removeValue(forKey: id)?.invalidate()
        }
        guard !wanted.isEmpty, ensurePermission() else { return }

        var failure: String?
        for app in wanted {
            let key = TapKey(processObjectIDs: app.processObjectIDs, deviceUID: device.uid)
            let gain = settings[app.id].gain
            if let tap = taps[app.id], tap.key != key {
                tap.invalidate()
                taps[app.id] = nil
            }
            if taps[app.id] == nil {
                do {
                    taps[app.id] = try AppTap(appName: app.owner.name, key: key, gain: gain)
                } catch {
                    failure = error.localizedDescription
                    continue
                }
            }
            guard let tap = taps[app.id] else { continue }
            tap.setGain(gain)
            if app.isPlaying { tap.start() } else { tap.stop() }
        }
        if problem != failure { problem = failure }
    }

    /// Returns true when taps may be created. Asks once; while the answer is pending, nothing is tapped.
    private func ensurePermission() -> Bool {
        switch AudioCapturePermission.status {
        case .authorized:
            if permissionDenied { permissionDenied = false }
            return true
        case .denied:
            if !permissionDenied { permissionDenied = true }
            return false
        case .unknown:
            // Preflight can stay "unknown" when the SPI is missing; trust the request's answer then.
            if permissionGranted { return true }
            guard !permissionRequested else { return false }
            permissionRequested = true
            AudioCapturePermission.request { [weak self] granted in
                self?.permissionGranted = granted
                self?.permissionDenied = !granted
                self?.refresh()
            }
            return false
        }
    }

    private func removeAllTaps() {
        for tap in taps.values { tap.invalidate() }
        taps.removeAll()
    }

    // MARK: Persistence

    private static func loadSettings() -> VolumeSettings {
        guard let data = UserDefaults.standard.data(forKey: settingsKey),
            let settings = try? JSONDecoder().decode(VolumeSettings.self, from: data)
        else { return VolumeSettings() }
        return settings
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.settingsKey)
    }
}
