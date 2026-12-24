import Foundation

/// The places that know something about devices. None of them knows everything.
public enum DeviceSource: CaseIterable, Sendable {
    /// Sound devices tell when headphones come and go.
    case sound
    /// The same for keyboards, mice and trackpads.
    case input
    /// The list of batteries, where a device may stay although it is connected to a phone.
    case power

    var tellsPresence: Bool { self != .power }
}

/// One device as one source sees it.
public struct DeviceSighting: Equatable, Sendable {
    public var address: String?
    public var name: String
    public var kind: Device.Kind?
    public var charge: DeviceCharge

    /// - Parameter address: anything that has a Bluetooth address in it, however it is written.
    public init(address: String?, name: String, kind: Device.Kind?, charge: DeviceCharge = DeviceCharge()) {
        self.address = address.flatMap(Self.address)
        self.name = name
        self.kind = kind
        self.charge = charge
    }

    /// The name decides only when one of the sources does not know the address.
    func isSame(as other: DeviceSighting) -> Bool {
        if let address, let theirs = other.address { return address == theirs }
        return name.lowercased() == other.name.lowercased()
    }

    static func address(in text: String) -> String? {
        guard let place = text.range(of: "([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}", options: .regularExpression) else { return nil }
        return text[place].uppercased().filter(\.isHexDigit)
    }
}

extension DeviceSighting {
    /// - Parameter input: the properties of an `IOHIDDevice`. Only Bluetooth counts:
    ///   one hub or receiver on a cable shows up as several devices that nobody has ever connected.
    public init?(input: [String: Any]) {
        guard
            let transport = input["Transport"] as? String, transport.hasPrefix("Bluetooth"),
            let name = (input["Product"] as? String)?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
            input["PrimaryUsagePage"] as? Int == 1
        else { return nil }
        let kind: Device.Kind
        switch input["PrimaryUsage"] as? Int {
        case 1, 2: kind = name.localizedCaseInsensitiveContains("trackpad") ? .trackpad : .mouse
        case 6, 7: kind = .keyboard
        case 4, 5: kind = .gameController
        default: return nil
        }
        self.init(
            address: input["DeviceAddress"] as? String ?? input["SerialNumber"] as? String, name: name, kind: kind,
            charge: DeviceCharge(whole: (input["BatteryPercent"] as? Int)?.clamped(to: 0...100))
        )
    }

    /// Earbuds and their case are separate batteries with a common group.
    public static func batteries(_ sources: [[String: Any]]) -> [DeviceSighting] {
        var groups: [(key: String, sighting: DeviceSighting)] = []
        for source in sources {
            guard
                source["Type"] as? String == "Accessory Source", source["Is Present"] as? Bool != false,
                let name = source["Name"] as? String, let level = BatteryReading.percent(of: source)
            else { continue }
            let identifier = source["Accessory Identifier"] as? String
            let key = source["Group Identifier"].map { "\($0)" } ?? identifier ?? name
            let index = groups.firstIndex { $0.key == key } ?? groups.count
            if index == groups.count {
                let kind = (source["Accessory Category"] as? String).flatMap(Self.kind(ofCategory:))
                groups.append((key, DeviceSighting(address: identifier, name: name, kind: kind)))
            }
            let isCharging = source["Is Charging"] as? Bool == true
            switch source["Part Identifier"] as? String {
            case "Left": groups[index].sighting.charge.set(.left, to: level, isCharging: isCharging)
            case "Right": groups[index].sighting.charge.set(.right, to: level, isCharging: isCharging)
            case "Case": groups[index].sighting.charge.box = level
            default: groups[index].sighting.charge.set(.whole, to: level, isCharging: isCharging)
            }
        }
        return groups.map(\.sighting)
    }

    private static func kind(ofCategory category: String) -> Device.Kind? {
        switch category {
        case "Keyboard": .keyboard
        case "Mouse": .mouse
        case "Trackpad": .trackpad
        case "Game Controller": .gameController
        case "Speaker": .speaker
        case "Headphone", "Headset": .headphones
        default: nil
        }
    }
}
