import CoreAudio
import Dispatch

public func propertyAddress(
    _ selector: AudioObjectPropertySelector,
    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
}

/// Owns Core Audio property listeners. Handlers run on the main actor, and never after they're removed.
/// Call `removeAll()` before letting go of one; the listeners don't stop by themselves.
///
/// Uses the function-pointer API on purpose. Swift wraps a closure in a new block for each call, so
/// `AudioObjectRemovePropertyListenerBlock` never finds the block that was added: it returns `noErr`
/// and the listener stays, leaking memory and still firing.
@MainActor
public final class PropertyListeners {
    private struct Entry {
        let id: UInt
        let object: AudioObjectID
        let selector: AudioObjectPropertySelector
    }

    /// Handlers by listener ID. Core Audio gets the ID, not a pointer to the handler, so a
    /// notification already on its way when a listener is removed finds nothing here and is dropped.
    private static var handlers: [UInt: @MainActor () -> Void] = [:]
    private static var lastID: UInt = 0

    /// Core Audio calls this on one of its own threads.
    private static let notify: AudioObjectPropertyListenerProc = { _, _, _, clientData in
        let id = UInt(bitPattern: clientData)
        DispatchQueue.main.async {
            MainActor.assumeIsolated { PropertyListeners.handlers[id]?() }
        }
        return noErr
    }

    private var entries: [Entry] = []

    public init() {}

    public func add(
        _ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ handler: @escaping @MainActor () -> Void
    ) {
        Self.lastID += 1
        let entry = Entry(id: Self.lastID, object: object, selector: selector)
        var address = propertyAddress(selector)
        Self.handlers[entry.id] = handler
        guard AudioObjectAddPropertyListener(object, &address, Self.notify, Self.clientData(entry)) == noErr else {
            Self.handlers[entry.id] = nil
            return
        }
        entries.append(entry)
    }

    /// Removes every listener on one object. Safe when the object no longer exists.
    public func remove(from object: AudioObjectID) {
        entries.filter { $0.object == object }.forEach(Self.unregister)
        entries.removeAll { $0.object == object }
    }

    public func removeAll() {
        entries.forEach(Self.unregister)
        entries.removeAll()
    }

    private static func unregister(_ entry: Entry) {
        var address = propertyAddress(entry.selector)
        AudioObjectRemovePropertyListener(entry.object, &address, notify, clientData(entry))
        handlers[entry.id] = nil
    }

    private static func clientData(_ entry: Entry) -> UnsafeMutableRawPointer? {
        UnsafeMutableRawPointer(bitPattern: entry.id)
    }
}
