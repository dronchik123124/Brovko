import LiveNotchCore
import Foundation

extension NoticeModel.Battery {
    /// Follows the battery: right after the cable it is only connected, and a second later it charges.
    var title: LocalizedStringResource {
        switch news {
        case .pluggedIn, .charged: reading.isFull ? "Charged" : reading.isCharging ? "Charging" : "Connected to power"
        case .unplugged: "On battery"
        case .low: "Low battery"
        case .lowPowerOn: "Low Power Mode is on"
        case .lowPowerOff: "Low Power Mode is off"
        }
    }

    @MainActor
    func time(in localizer: Localizer) -> String? {
        guard let minutes = reading.minutes, [.pluggedIn, .unplugged, .low].contains(news) else { return nil }
        let style = Duration.UnitsFormatStyle.units(allowed: [.hours, .minutes], width: .narrow, maximumUnitCount: 2)
        let time = Duration.seconds(minutes * 60).formatted(style.locale(localizer.locale))
        return localizer(reading.isPluggedIn ? "\(time) to full" : "\(time) left")
    }
}

extension DeviceNews {
    var isGoodbye: Bool { if case .disconnected = self { true } else { false } }

    @MainActor
    func details(in localizer: Localizer) -> String {
        switch self {
        case .disconnected: return localizer("Disconnected")
        case .low: return localizer("Low battery")
        case .connected: break
        }
        let charge = device.charge
        // One number is in the ring already
        guard charge.left != nil || charge.right != nil else { return localizer("Connected") }
        return [
            charge.left.map { localizer("L \($0)%") }, charge.right.map { localizer("R \($0)%") }, charge.box.map { localizer("Case \($0)%") },
        ].compactMap(\.self).joined(separator: "  ")
    }
}

extension FocusMode {
    @MainActor
    func title(in localizer: Localizer) -> String { name ?? localizer(kind.title) }
}

extension FocusMode.Kind {
    var title: LocalizedStringResource {
        switch self {
        case .doNotDisturb: "Do Not Disturb"
        case .sleep: "Sleep"
        case .work: "Work"
        case .personal: "Personal"
        case .driving: "Driving"
        case .fitness: "Fitness"
        case .gaming: "Gaming"
        case .mindfulness: "Mindfulness"
        // The same word is already a tool of a session, and Ukrainian needs another form of it here
        case .reading: LocalizedStringResource("focus.reading", defaultValue: "Reading")
        case .other: "Focus"
        }
    }
}
