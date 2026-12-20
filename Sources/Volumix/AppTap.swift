import CoreAudio
import VolumixCore
import Foundation
import Synchronization

/// What a tap was built for. If either part changes, the tap is rebuilt.
struct TapKey: Equatable {
    let processObjectIDs: [AudioObjectID]
    let deviceUID: String
}

/// Gain shared between the main thread (writes the target) and the I/O thread (ramps toward it).
private final class GainControl: @unchecked Sendable {
    private let target: Atomic<UInt32>
    /// Touched only on the I/O thread.
    private var current: Float

    init(_ gain: Float) {
        target = Atomic(gain.bitPattern)
        current = gain
    }

    func set(_ gain: Float) { target.store(gain.bitPattern, ordering: .relaxed) }

    func render(input: UnsafeMutableAudioBufferListPointer, firstTapBuffer: Int, output: UnsafeMutableAudioBufferListPointer) {
        let end = Float(bitPattern: target.load(ordering: .relaxed))
        GainRenderer.render(input: input, firstTapBuffer: firstTapBuffer, output: output, startGain: current, endGain: end)
        current = end
    }
}

/// One app's audio path: a muted process tap on the app, inside a private aggregate device that
/// plays the tapped audio (with gain) to the real output device.
///
/// The tap mutes the app as soon as it exists, so the I/O must run while the app plays or the app
/// goes silent. The I/O is stopped while the app is quiet so Volumix doesn't keep audio hardware
/// (and the Mac) awake.
@MainActor
final class AppTap {
    let key: TapKey
    private let gain: GainControl
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private(set) var isRunning = false

    init(appName: String, key: TapKey, gain initialGain: Float) throws {
        self.key = key
        gain = GainControl(initialGain)
        do {
            try build(appName: appName)
        } catch {
            invalidate()
            throw error
        }
    }

    private func build(appName: String) throws {
        let description = CATapDescription(stereoMixdownOfProcesses: key.processObjectIDs)
        description.uuid = UUID()
        description.name = "Volumix: \(appName)"
        description.isPrivate = true
        description.muteBehavior = .muted
        try check(AudioHardwareCreateProcessTap(description, &tapID), "tap \(appName)")

        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Volumix: \(appName)",
            kAudioAggregateDeviceUIDKey: "dev.gridloc.volumix.\(UUID().uuidString)",
            kAudioAggregateDeviceMainSubDeviceKey: key.deviceUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: key.deviceUID]],
            kAudioAggregateDeviceTapListKey: [
                [kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]
            ],
        ]
        try check(
            AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &aggregateID),
            "create the audio device for \(appName)")

        // The aggregate's inputs are the output device's own inputs (a USB interface's mic, say)
        // followed by the tap's one stereo stream. Skip the device inputs.
        let firstTapBuffer = max(AudioObjects.inputStreamCount(of: aggregateID) - 1, 0)
        let gain = gain
        // @Sendable keeps the block off the main actor: CoreAudio calls it on its I/O thread, and a
        // main-actor block there traps at Swift 6's runtime isolation check.
        try check(
            AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, nil) { @Sendable _, input, _, output, _ in
                gain.render(
                    input: UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input)),
                    firstTapBuffer: firstTapBuffer,
                    output: UnsafeMutableAudioBufferListPointer(output))
            },
            "start audio for \(appName)")
    }

    func setGain(_ value: Float) { gain.set(value) }

    func start() {
        guard !isRunning, let procID else { return }
        isRunning = AudioDeviceStart(aggregateID, procID) == noErr
    }

    func stop() {
        guard isRunning, let procID else { return }
        AudioDeviceStop(aggregateID, procID)
        isRunning = false
    }

    /// Tears everything down; the app's audio goes back to playing directly.
    func invalidate() {
        stop()
        if let procID {
            AudioDeviceDestroyIOProcID(aggregateID, procID)
            self.procID = nil
        }
        if aggregateID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = AudioObjectID(kAudioObjectUnknown)
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }
    }
}
