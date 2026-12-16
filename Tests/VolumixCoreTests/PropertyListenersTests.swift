import CoreAudio
import Foundation
import Testing

@testable import VolumixCore

private let system = AudioObjectID(kAudioObjectSystemObject)
private let notificationTimeout: Duration = .seconds(5)
/// How long to wait for listeners that shouldn't fire, once one that should has fired.
private let settleTime: Duration = .milliseconds(300)

/// Changes the system's device list as this process sees it, by adding an empty private device.
@MainActor
private func withPrivateDevice(_ body: @MainActor () async throws -> Void) async throws {
    let description: [String: Any] = [
        kAudioAggregateDeviceNameKey: "Volumix listener test",
        kAudioAggregateDeviceUIDKey: "dev.gridloc.volumix.test.\(UUID().uuidString)",
        kAudioAggregateDeviceIsPrivateKey: true,
    ]
    var device = AudioObjectID(kAudioObjectUnknown)
    try #require(AudioHardwareCreateAggregateDevice(description as CFDictionary, &device) == noErr)
    defer { AudioHardwareDestroyAggregateDevice(device) }
    try await body()
}

@MainActor
private final class Counts {
    var kept = 0
    var removed = 0
}

/// Adds one listener that stays and several that `remove` takes away, then checks which ones fire.
@MainActor
private func expectRemovedListenersStaySilent(_ remove: (PropertyListeners) -> Void) async throws {
    let counts = Counts()
    let kept = PropertyListeners()
    defer { kept.removeAll() }
    kept.add(system, kAudioHardwarePropertyDevices) { counts.kept += 1 }

    let removed = PropertyListeners()
    for _ in 0..<20 {
        removed.add(system, kAudioHardwarePropertyDevices) { counts.removed += 1 }
        remove(removed)
    }

    try await withPrivateDevice {
        let deadline = ContinuousClock.now + notificationTimeout
        while counts.kept == 0, ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        try await Task.sleep(for: settleTime)
    }
    #expect(counts.kept > 0)
    #expect(counts.removed == 0)
}

@MainActor
@Suite(.serialized)
struct PropertyListenersTests {
    @Test func removeAllStopsListeners() async throws {
        try await expectRemovedListenersStaySilent { $0.removeAll() }
    }

    @Test func removeFromObjectStopsItsListeners() async throws {
        try await expectRemovedListenersStaySilent { $0.remove(from: system) }
    }

    @Test func removingFreesTheHandler() {
        final class Token {}
        weak var leaked: Token?
        let listeners = PropertyListeners()
        do {
            let token = Token()
            leaked = token
            listeners.add(system, kAudioHardwarePropertyDevices) { _ = token }
        }
        #expect(leaked != nil)
        listeners.removeAll()
        #expect(leaked == nil)
    }
}
