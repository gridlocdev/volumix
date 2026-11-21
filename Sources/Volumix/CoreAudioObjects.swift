import CoreAudio
import Foundation

struct CoreAudioError: LocalizedError {
    let action: String
    let status: OSStatus

    var errorDescription: String? { "Couldn't \(action) (Core Audio error \(fourCC(status)))." }
}

func check(_ status: OSStatus, _ action: String) throws {
    guard status == noErr else { throw CoreAudioError(action: action, status: status) }
}

/// Core Audio errors are usually four-character codes like 'who?'.
private func fourCC(_ status: OSStatus) -> String {
    let bytes = withUnsafeBytes(of: UInt32(bitPattern: status).bigEndian) { Array($0) }
    if bytes.allSatisfy({ (0x20...0x7E).contains($0) }) { return "'\(String(decoding: bytes, as: UTF8.self))'" }
    return String(status)
}

func propertyAddress(
    _ selector: AudioObjectPropertySelector,
    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
}

/// Thin typed readers over AudioObjectGetPropertyData.
enum AudioObjects {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    static func value<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, as _: T.Type) -> T? {
        var address = propertyAddress(selector)
        var size = UInt32(MemoryLayout<T>.size)
        let pointer = UnsafeMutablePointer<T>.allocate(capacity: 1)
        defer { pointer.deallocate() }
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, pointer) == noErr else { return nil }
        return pointer.move()
    }

    static func array<T>(
        _ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, of _: T.Type
    ) -> [T] {
        var address = propertyAddress(selector, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        let count = Int(size) / MemoryLayout<T>.stride
        let pointer = UnsafeMutablePointer<T>.allocate(capacity: count)
        defer { pointer.deallocate() }
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, pointer) == noErr else { return [] }
        return Array(UnsafeBufferPointer(start: pointer, count: Int(size) / MemoryLayout<T>.stride))
    }

    static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = propertyAddress(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    // MARK: Processes

    static func processObjectIDs() -> [AudioObjectID] {
        array(system, kAudioHardwarePropertyProcessObjectList, of: AudioObjectID.self)
    }

    static func pid(of process: AudioObjectID) -> pid_t? {
        value(process, kAudioProcessPropertyPID, as: pid_t.self)
    }

    static func isRunningOutput(_ process: AudioObjectID) -> Bool {
        (value(process, kAudioProcessPropertyIsRunningOutput, as: UInt32.self) ?? 0) != 0
    }

    // MARK: Devices

    static func defaultOutputDevice() -> AudioDeviceID? {
        let id = value(system, kAudioHardwarePropertyDefaultOutputDevice, as: AudioDeviceID.self)
        return id == kAudioObjectUnknown ? nil : id
    }

    static func inputStreamCount(of device: AudioDeviceID) -> Int {
        array(device, kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeInput, of: AudioStreamID.self).count
    }
}

/// An output device, identified by both its live ID and its persistent UID.
struct OutputDevice: Equatable {
    let id: AudioDeviceID
    let uid: String
    let name: String

    static func current() -> OutputDevice? {
        guard let id = AudioObjects.defaultOutputDevice(),
            let uid = AudioObjects.string(id, kAudioDevicePropertyDeviceUID)
        else { return nil }
        let name = AudioObjects.string(id, kAudioObjectPropertyName) ?? "Output"
        return OutputDevice(id: id, uid: uid, name: name)
    }
}

/// Owns property listeners and removes them all at once. Callbacks arrive on the main queue.
@MainActor
final class PropertyListeners {
    private struct Entry {
        let object: AudioObjectID
        var address: AudioObjectPropertyAddress
        let block: AudioObjectPropertyListenerBlock
    }

    private var entries: [Entry] = []

    func add(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ handler: @escaping @MainActor () -> Void) {
        var address = propertyAddress(selector)
        let block: AudioObjectPropertyListenerBlock = { _, _ in MainActor.assumeIsolated { handler() } }
        guard AudioObjectAddPropertyListenerBlock(object, &address, .main, block) == noErr else { return }
        entries.append(Entry(object: object, address: address, block: block))
    }

    func removeAll() {
        for var entry in entries {
            AudioObjectRemovePropertyListenerBlock(entry.object, &entry.address, .main, entry.block)
        }
        entries.removeAll()
    }
}
