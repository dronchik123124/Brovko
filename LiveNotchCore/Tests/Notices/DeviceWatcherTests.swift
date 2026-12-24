import Testing
@testable import LiveNotchCore

struct DeviceWatcherTests {
    private static let airPods = DeviceSighting(address: "AA-BB-CC-00-11-22:output", name: "AirPods", kind: .airPodsPro)
    private static let mouse = DeviceSighting(address: "aa:bb:cc:00:11:33", name: "Mouse", kind: .mouse)

    private var watcher = DeviceWatcher()
    private var settings = DeviceSettings()
    private var now = 1000.0

    /// Every source has already said that there is nothing.
    init() {
        for source in DeviceSource.allCases { _ = watcher.receive([], from: source, at: now, settings: settings) }
    }

    @discardableResult
    private mutating func see(_ sightings: DeviceSighting..., from source: DeviceSource = .sound, after seconds: Double = 1) -> DeviceNews? {
        now += seconds
        return watcher.receive(sightings, from: source, at: now, settings: settings)
    }

    private mutating func check(after seconds: Double) -> DeviceNews? {
        now += seconds
        return watcher.check(at: now, settings: settings)
    }

    private func battery(_ sighting: DeviceSighting, _ charge: DeviceCharge, address: String? = nil) -> DeviceSighting {
        DeviceSighting(address: address, name: sighting.name, kind: nil, charge: charge)
    }

    @Test mutating func whatWasConnectedBeforeIsNotNews() {
        var watcher = DeviceWatcher()
        #expect(watcher.receive([Self.airPods], from: .sound, at: 0, settings: settings) == nil)
        #expect(watcher.receive([Self.mouse], from: .input, at: 0, settings: settings) == nil)
        #expect(watcher.receive([battery(Self.mouse, DeviceCharge(whole: 3))], from: .power, at: 0, settings: settings) == nil)
        #expect(watcher.devices.map(\.name) == ["AirPods", "Mouse"])
        #expect(watcher.devices.last?.charge.level == 3)
    }

    @Test mutating func tellsWhoComesAndGoes() {
        guard case .connected(let device) = see(Self.airPods) else { Issue.record("no news"); return }
        #expect(device.kind == .airPodsPro)
        #expect(device.id == "AABBCC001122")
        #expect(see() == nil)
        #expect(watcher.nextCheck == now + DeviceWatcher.patience)
        #expect(check(after: DeviceWatcher.patience) == .disconnected(device))
        #expect(watcher.devices.isEmpty)
        #expect(watcher.nextCheck == nil)
    }

    @Test mutating func aShortDropIsNotNews() {
        see(Self.airPods)
        see()
        #expect(see(Self.airPods, after: 2) == nil)
        #expect(watcher.nextCheck == nil)
    }

    @Test mutating func aBatteryAloneIsNotAConnectedDevice() {
        // Earbuds connected to a phone may still be in the list of batteries
        #expect(see(battery(Self.airPods, DeviceCharge(left: 50, right: 60)), from: .power) == nil)
        #expect(watcher.devices.isEmpty)
        #expect(see(Self.airPods)?.device.charge.level == 50)
    }

    @Test mutating func theNumberArrivesLater() {
        #expect(see(Self.airPods)?.device.charge.isEmpty == true)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 80, right: 70, box: 10)), from: .power) == nil)
        #expect(watcher.devices.first?.charge == DeviceCharge(left: 80, right: 70, box: 10))
    }

    @Test mutating func oneDeviceFromTwoSourcesIsOneDevice() {
        #expect(see(Self.airPods) != nil)
        #expect(see(DeviceSighting(address: "aa-bb-cc-00-11-22", name: "Other name", kind: .keyboard), from: .input) == nil)
        #expect(watcher.devices.count == 1)
        // Two of a kind have the same name but not the same address
        #expect(see(Self.airPods, DeviceSighting(address: "11-22-33-44-55-66", name: "AirPods", kind: .airPods)) != nil)
        #expect(watcher.devices.count == 2)
    }

    @Test mutating func theListOfBatteriesKnowsATrackpad() {
        see(DeviceSighting(address: nil, name: "Pad", kind: .mouse), from: .input)
        see(DeviceSighting(address: nil, name: "Pad", kind: .trackpad, charge: DeviceCharge(whole: 90)), from: .power)
        #expect(watcher.devices.first?.kind == .trackpad)
        // But it calls every AirPods just headphones
        see(Self.airPods)
        see(DeviceSighting(address: nil, name: "AirPods", kind: .headphones, charge: DeviceCharge(whole: 90)), from: .power)
        #expect(watcher.devices.first { $0.name == "AirPods" }?.kind == .airPodsPro)
    }

    @Test mutating func warnsOnceUntilItIsCharged() {
        see(Self.mouse, from: .input)
        see(battery(Self.mouse, DeviceCharge(whole: 60)), from: .power)
        #expect(see(battery(Self.mouse, DeviceCharge(whole: 20)), from: .power, after: 900) == .low(watcher.devices[0]))
        #expect(see(battery(Self.mouse, DeviceCharge(whole: 22)), from: .power, after: 900) == nil)
        #expect(see(battery(Self.mouse, DeviceCharge(whole: 19)), from: .power, after: 900) == nil)
        #expect(see(battery(Self.mouse, DeviceCharge(whole: 19, charging: [.whole])), from: .power, after: 900) == nil)
        #expect(see(battery(Self.mouse, DeviceCharge(whole: 18)), from: .power, after: 900) != nil)
    }

    /// The right one goes into the case and comes back, and the left one is in the ear all the time.
    @Test mutating func anEarbudThatWasNotChargedDoesNotWarnAgain() {
        see(Self.airPods)
        see(battery(Self.airPods, DeviceCharge(left: 40, right: 60)), from: .power)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 18, right: 40)), from: .power, after: 900) == .low(watcher.devices[0]))
        #expect(see(battery(Self.airPods, DeviceCharge(left: 17, right: 45, charging: [.right])), from: .power, after: 60) == nil)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 16, right: 60)), from: .power, after: 60) == nil)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 5, right: 60, charging: [.right])), from: .power, after: 900) == nil)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 9, right: 60, charging: [.left])), from: .power, after: 60) == nil)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 12, right: 58)), from: .power, after: 60) == .low(watcher.devices[0]))
    }

    @Test mutating func theEarbudInTheEarWarnsWhileTheOtherOneCharges() {
        see(Self.airPods)
        see(battery(Self.airPods, DeviceCharge(left: 40, right: 5, charging: [.right])), from: .power)
        let news = see(battery(Self.airPods, DeviceCharge(left: 19, right: 12, charging: [.right])), from: .power, after: 900)
        #expect(news == .low(watcher.devices[0]))
        #expect(news?.device.charge.level == 19)
    }

    @Test mutating func aPairThatGoesDownTogetherWarnsOnce() {
        see(Self.airPods)
        see(battery(Self.airPods, DeviceCharge(left: 30, right: 32)), from: .power)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 20, right: 22)), from: .power, after: 900) != nil)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 18, right: 20)), from: .power, after: 900) == nil)
        // The person has heard about both, so taking one of them out of the ear is no news
        #expect(see(battery(Self.airPods, DeviceCharge(left: 18, right: 19, charging: [.left])), from: .power, after: 60) == nil)
    }

    @Test func theRingIsAboutWhatIsInUse() {
        let one = DeviceCharge(left: 18, right: 5, box: 60, charging: [.right]), none = DeviceCharge(left: 18, right: 5, charging: [.left, .right])
        #expect(one.level == 18 && !one.isCharging)
        #expect(none.level == 5 && none.isCharging)
        #expect(DeviceCharge(whole: 40, charging: [.whole]).isCharging)
        #expect(!DeviceCharge(box: 40).isCharging)
    }

    @Test mutating func aLowDeviceIsIntroducedOnlyOnce() {
        see(Self.airPods)
        #expect(see(battery(Self.airPods, DeviceCharge(whole: 9)), from: .power) == nil)
        #expect(see(battery(Self.airPods, DeviceCharge(whole: 8)), from: .power, after: 600) == nil)

        settings.tellsConnected = false
        #expect(see(Self.airPods, Self.mouse) == nil)
        #expect(see(battery(Self.mouse, DeviceCharge(whole: 9)), from: .power) == .low(watcher.devices[1]))
    }

    @Test mutating func aNumberThatComesAfterTheFirstNoticeStillWarns() {
        see(Self.airPods)
        let news = see(battery(Self.airPods, DeviceCharge(left: 9, right: 9)), from: .power, after: settings.duration)
        #expect(news == .low(watcher.devices[0]))
    }

    @Test mutating func theCaseAloneDoesNotWarn() {
        see(Self.airPods)
        #expect(see(battery(Self.airPods, DeviceCharge(left: 80, right: 80, box: 3)), from: .power, after: 60) == nil)
    }

    @Test mutating func devicesComeBackSilentlyAfterSleep() {
        see(Self.mouse, from: .input)
        see(battery(Self.mouse, DeviceCharge(whole: 10)), from: .power, after: 60)
        watcher.fallAsleep()
        see(from: .input)
        #expect(check(after: 5000) == nil)
        #expect(watcher.devices.isEmpty)
        now += 5000
        watcher.wakeUp(at: now)
        #expect(see(Self.mouse, from: .input, after: 4) == nil)
        // It has warned before sleep
        #expect(see(battery(Self.mouse, DeviceCharge(whole: 9)), from: .power, after: 1) == nil)
        #expect(watcher.devices.count == 1)
        // Something that was not there before is news even now
        #expect(see(Self.airPods, after: 1) == .connected(watcher.devices[1]))
    }

    @Test mutating func whatStayedAwayDuringSleepIsNotNews() {
        see(Self.mouse, from: .input)
        watcher.fallAsleep()
        watcher.wakeUp(at: now + 100)
        now += 100
        #expect(see(from: .input) == nil)
        #expect(check(after: 4) == nil)
        #expect(watcher.devices.isEmpty)
    }

    @Test mutating func saysNothingWhenItIsOff() {
        settings.isOn = false
        #expect(see(Self.airPods) == nil)
        settings.isOn = true
        #expect(see(Self.airPods) == nil)
        settings.tellsDisconnected = false
        see()
        #expect(check(after: 10) == nil)
    }
}

struct DeviceSightingTests {
    private static var keyboard: [String: Any] {
        [
            "Transport": "Bluetooth", "Product": "Keyboard", "PrimaryUsagePage": 1, "PrimaryUsage": 6,
            "DeviceAddress": "aa-bb-cc-00-11-22", "BatteryPercent": 71,
        ]
    }

    private static func input(_ changes: [String: Any]) -> DeviceSighting? {
        DeviceSighting(input: keyboard.merging(changes) { $1 })
    }

    @Test func readsAnInputDevice() {
        let expected = DeviceSighting(address: "AA:BB:CC:00:11:22", name: "Keyboard", kind: .keyboard, charge: DeviceCharge(whole: 71))
        #expect(Self.input([:]) == expected)
        #expect(Self.input(["PrimaryUsage": 2])?.kind == .mouse)
        #expect(Self.input(["PrimaryUsage": 2, "Product": "Magic Trackpad"])?.kind == .trackpad)
        #expect(Self.input(["Transport": "Bluetooth Low Energy", "PrimaryUsage": 5])?.kind == .gameController)
    }

    @Test func leavesOutCablesAndButtonsOfHeadphones() {
        #expect(Self.input(["Transport": "USB"]) == nil)
        #expect(Self.input(["PrimaryUsagePage": 12, "PrimaryUsage": 1]) == nil)
        #expect(Self.input(["Product": " "]) == nil)
        #expect(DeviceSighting(input: [:]) == nil)
    }

    @Test func putsThePartsOfEarbudsTogether() {
        func part(_ name: String, _ level: Int, charging: Bool = false) -> [String: Any] {
            [
                "Type": "Accessory Source", "Name": "Earbuds", "Group Identifier": 7, "Part Identifier": name,
                "Current Capacity": level, "Max Capacity": 100, "Is Charging": charging, "Accessory Category": "Headphone",
            ]
        }
        let mouse: [String: Any] = [
            "Type": "Accessory Source", "Name": "Mouse", "Accessory Identifier": "aa-bb-cc-00-11-22", "Current Capacity": 40,
            "Accessory Category": "Mouse", "Is Charging": true,
        ]
        let found = DeviceSighting.batteries([
            part("Left", 80), mouse, part("Right", 75, charging: true), part("Case", 20, charging: true), ["Name": "Junk"],
        ])
        #expect(found == [
            DeviceSighting(address: nil, name: "Earbuds", kind: .headphones, charge: DeviceCharge(left: 80, right: 75, box: 20, charging: [.right])),
            DeviceSighting(address: "aa-bb-cc-00-11-22", name: "Mouse", kind: .mouse, charge: DeviceCharge(whole: 40, charging: [.whole])),
        ])
    }
}
