import LiveNotchCore
import Foundation
import IOKit.ps

enum PowerSources {
    static func descriptions(in snapshot: CFTypeRef) -> [[String: Any]] {
        let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] ?? []
        return list.compactMap { IOPSGetPowerSourceDescription(snapshot, $0)?.takeUnretainedValue() as? [String: Any] }
    }

    /// Nothing on a Mac without a battery.
    static var battery: BatteryReading? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return nil }
        let isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        return descriptions(in: snapshot).lazy.compactMap { BatteryReading(powerSource: $0, isLowPower: isLowPower) }.first
    }
}

/// Hears every change of the battery. macOS calls, nobody has to ask.
@MainActor
final class BatteryMonitor {
    var changed: (BatteryReading) -> Void = { _ in }

    private var source: CFRunLoopSource?
    private var observer: NSObjectProtocol?

    func start() {
        guard source == nil else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.read() }
        }, context)?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
        observer = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.read() } }
        read()
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        source = nil
        observer = nil
    }

    private func read() { PowerSources.battery.map(changed) }
}
