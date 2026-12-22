import CoreAudio
import Foundation

/// One object of CoreAudio, for example a device, with its properties.
struct AudioObject: Hashable {
    static let system = AudioObject(id: AudioObjectID(kAudioObjectSystemObject))

    let id: AudioObjectID

    struct Property {
        var address: AudioObjectPropertyAddress

        init(
            _ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
            element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
        ) {
            address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
        }
    }

    /// - Parameter initial: tells the type and the size of the value, it is never returned.
    func value<Value: BitwiseCopyable>(_ property: Property, like initial: Value) -> Value? {
        var address = property.address, value = initial, size = UInt32(MemoryLayout<Value>.size)
        return AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    func objects(_ property: Property) -> [AudioObject] {
        var address = property.address, size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var list = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &list) == noErr else { return [] }
        // The list may have become shorter between the two calls
        return list.prefix(Int(size) / MemoryLayout<AudioObjectID>.stride).map(AudioObject.init)
    }

    func string(_ property: Property) -> String? {
        var address = property.address, size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var value: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    func has(_ property: Property) -> Bool {
        var address = property.address
        return AudioObjectHasProperty(id, &address)
    }

    func canSet(_ property: Property) -> Bool {
        var address = property.address, isSettable = DarwinBoolean(false)
        return AudioObjectHasProperty(id, &address)
            && AudioObjectIsPropertySettable(id, &address, &isSettable) == noErr && isSettable.boolValue
    }

    func set<Value: BitwiseCopyable>(_ property: Property, to value: Value) -> Bool {
        var address = property.address, value = value
        return AudioObjectSetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &value) == noErr
    }
}

/// Hears changes of some properties until `stop`.
final class AudioObjectListener: @unchecked Sendable {
    private let object: AudioObject
    private let changed: @Sendable () -> Void
    private var addresses: [AudioObjectPropertyAddress]

    /// The variant of this call that takes a block cannot be undone from Swift:
    /// every use wraps the closure into another block, and CoreAudio does not recognise it.
    private static let callback: AudioObjectPropertyListenerProc = { _, _, _, context in
        guard let context else { return noErr }
        Unmanaged<AudioObjectListener>.fromOpaque(context).takeUnretainedValue().changed()
        return noErr
    }

    /// - Parameter changed: called on a thread of CoreAudio.
    init(_ object: AudioObject, _ properties: [AudioObject.Property], changed: @escaping @Sendable () -> Void) {
        self.object = object
        self.changed = changed
        addresses = properties.map(\.address)
        let context = Unmanaged.passRetained(self).toOpaque()
        for index in addresses.indices { AudioObjectAddPropertyListener(object.id, &addresses[index], Self.callback, context) }
    }

    func stop() {
        guard !addresses.isEmpty else { return }
        let context = Unmanaged.passUnretained(self)
        for index in addresses.indices {
            AudioObjectRemovePropertyListener(object.id, &addresses[index], Self.callback, context.toOpaque())
        }
        addresses = []
        // A callback may be running at this very moment and still needs the object
        DispatchQueue.global().asyncAfter(deadline: .now() + 1) { context.release() }
    }
}
