public enum DeviceNews: Equatable, Sendable {
    case connected(Device)
    case disconnected(Device)
    case low(Device)

    public var device: Device {
        switch self {
        case .connected(let device), .disconnected(let device), .low(let device): device
        }
    }

    /// The same news with what has become known since then.
    public func about(_ device: Device) -> DeviceNews {
        switch self {
        case .connected: .connected(device)
        case .disconnected: .disconnected(device)
        case .low: .low(device)
        }
    }
}

/// Puts together what the sources say and tells when a device comes, goes or gets low.
public struct DeviceWatcher: Sendable {
    /// Headphones go away for a moment when a call begins, and a weak connection drops and comes back.
    static let patience = 3.0
    /// After sleep the devices come back one by one, and nobody has to hear about each of them.
    static let awakening = 30.0
    static let slack = 5

    private struct Known: Sendable {
        var sighting: DeviceSighting
        var device: Device
        var since: Double
        var leavesAt: Double?
        /// What has been low since its last charge. The person has heard about it.
        var warned: Set<DeviceCharge.Part> = []
    }

    private var seen: [DeviceSource: [DeviceSighting]] = [:]
    private var known: [Known] = []
    /// What was connected when the lid closed.
    private var sleepers: [Known] = []
    private var isAsleep = false
    private var settlesAt = 0.0

    public init() {}

    public var devices: [Device] { known.map(\.device) }

    /// When to call `check` next.
    public var nextCheck: Double? { known.compactMap(\.leavesAt).min() }

    public mutating func receive(
        _ sightings: [DeviceSighting], from source: DeviceSource, at time: Double, settings: DeviceSettings
    ) -> DeviceNews? {
        // What was connected before Live Notch has started is not news
        let isFirst = seen[source] == nil
        seen[source] = sightings
        return update(at: time, isSilent: isFirst, settings: settings)
    }

    public mutating func check(at time: Double, settings: DeviceSettings) -> DeviceNews? {
        update(at: time, isSilent: false, settings: settings)
    }

    public mutating func fallAsleep() {
        isAsleep = true
        sleepers = known
    }

    public mutating func wakeUp(at time: Double) {
        isAsleep = false
        settlesAt = time + Self.awakening
    }

    private mutating func update(at time: Double, isSilent: Bool, settings: DeviceSettings) -> DeviceNews? {
        var news: [DeviceNews] = []
        let present = present()

        for sighting in present {
            let index: Int
            var isNew = false
            if let old = known.firstIndex(where: { $0.sighting.isSame(as: sighting) }) {
                index = old
            } else {
                index = known.count
                isNew = true
                known.append(Known(sighting: sighting, device: Self.device(sighting), since: time))
            }
            let id = known[index].device.id
            known[index].leavesAt = nil
            known[index].sighting = sighting
            known[index].device = Self.device(sighting)
            known[index].device.id = id

            if isNew {
                let returning = returning(sighting, at: time)
                known[index].warned = returning?.warned ?? []
                if isSilent || isAsleep || returning != nil {
                    known[index].since = -.infinity
                } else if settings.tellsConnected {
                    news.append(.connected(known[index].device))
                }
            }
            if isNewlyLow(index, settings: settings), !isSilent, !isAsleep {
                // The number arrives after the device. While its first notice is on screen, a low one is seen there
                let isIntroduced = settings.tellsConnected && time - known[index].since < settings.duration
                if !isIntroduced, settings.tellsLow { news.append(.low(known[index].device)) }
            }
        }

        for index in known.indices.reversed() where !present.contains(where: known[index].sighting.isSame) {
            guard let leavesAt = known[index].leavesAt else {
                known[index].leavesAt = time + Self.patience
                continue
            }
            guard time >= leavesAt else { continue }
            let gone = known.remove(at: index)
            if !isAsleep, returning(gone.sighting, at: time) == nil, settings.tellsDisconnected { news.append(.disconnected(gone.device)) }
        }
        return settings.isOn ? news.min { Self.rank($0) < Self.rank($1) } : nil
    }

    /// Everything that is here now, once for each device, with all that is known about it.
    private func present() -> [DeviceSighting] {
        var present: [DeviceSighting] = []
        for source in DeviceSource.allCases {
            for sighting in seen[source] ?? [] {
                guard let index = present.firstIndex(where: { $0.isSame(as: sighting) }) else {
                    if source.tellsPresence { present.append(sighting) }
                    continue
                }
                present[index].address = present[index].address ?? sighting.address
                if !sighting.charge.isEmpty { present[index].charge = sighting.charge }
                // The input list takes a trackpad for a mouse, the list of batteries knows better
                if let kind = sighting.kind, kind.isInput, present[index].kind?.isInput != false { present[index].kind = kind }
            }
        }
        return present
    }

    /// The device as it was before sleep, while it may still be on its way back.
    private func returning(_ sighting: DeviceSighting, at time: Double) -> Known? {
        time < settlesAt ? sleepers.first { $0.sighting.isSame(as: sighting) } : nil
    }

    /// Each warning comes once, until what it was about has been charged.
    private mutating func isNewlyLow(_ index: Int, settings: DeviceSettings) -> Bool {
        let charge = known[index].device.charge, limit = Int(settings.lowLevel)
        for (part, level) in charge.levels where charge.charging.contains(part) || level > limit + Self.slack {
            known[index].warned.remove(part)
        }
        let low = Set(charge.levelsInUse.filter { $0.value <= limit }.keys)
        // Two earbuds go down together, and one warning is enough for both
        let isNews = !low.isEmpty && low.isDisjoint(with: known[index].warned)
        known[index].warned.formUnion(low)
        return isNews
    }

    private static func device(_ sighting: DeviceSighting) -> Device {
        Device(
            id: sighting.address ?? sighting.name.lowercased(), name: sighting.name, kind: sighting.kind ?? .headphones,
            charge: sighting.charge
        )
    }

    private static func rank(_ news: DeviceNews) -> Int {
        switch news {
        case .connected: 0
        case .low: 1
        case .disconnected: 2
        }
    }
}
