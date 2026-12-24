import Testing
@testable import LiveNotchCore

struct BatteryWatcherTests {
    private var watcher = BatteryWatcher()
    private var settings = BatterySettings()
    private var now = 0.0

    @discardableResult
    private mutating func read(
        _ level: Int, plugged: Bool = false, charged: Bool = false, lowPower: Bool = false, after seconds: Double = 60
    ) -> BatteryNews? {
        now += seconds
        let reading = BatteryReading(
            level: level, isPluggedIn: plugged, isCharging: plugged && !charged, isCharged: charged, isLowPower: lowPower
        )
        return watcher.receive(reading, at: now, settings: settings)
    }

    @Test mutating func theFirstReadingIsNeverNews() {
        #expect(read(4, lowPower: true) == nil)
        #expect(read(4, lowPower: true) == nil)
    }

    @Test mutating func tellsAboutTheCable() {
        read(50)
        #expect(read(50, plugged: true) == .pluggedIn)
        #expect(read(51, plugged: true) == nil)
        #expect(read(51) == .unplugged)
        settings.tellsPower = false
        #expect(read(51, plugged: true) == nil)
    }

    @Test mutating func warnsOnceAtTheLevelAndOnceMoreAtTheEnd() {
        read(22)
        #expect(read(21) == nil)
        #expect(read(20) == .low)
        // The number may go back and forth by a percent or two
        #expect(read(21) == nil)
        #expect(read(20) == nil)
        #expect(read(6) == nil)
        #expect(read(5) == .low)
        #expect(read(4) == nil)
    }

    @Test mutating func aLevelThatFellDuringSleepIsStillNews() {
        read(60)
        #expect(read(12, after: 30_000) == .low)
        #expect(read(11) == nil)
    }

    @Test mutating func warnsAgainAfterItWasCharged() {
        read(21)
        #expect(read(20) == .low)
        #expect(read(20, plugged: true) == .pluggedIn)
        #expect(read(40, plugged: true) == nil)
        #expect(read(40) == .unplugged)
        #expect(read(20) == .low)
    }

    @Test mutating func aCablePulledOutAtALowLevelIsOneNotice() {
        read(15, plugged: true)
        #expect(read(15) == .unplugged)
        #expect(read(14) == nil)
        settings.tellsPower = false
        read(14, plugged: true)
        #expect(read(14) == .low)
    }

    @Test mutating func tellsThatItIsFullOnceForEachCharge() {
        read(98)
        read(98, plugged: true)
        #expect(read(100, plugged: true) == .charged)
        #expect(read(99, plugged: true) == nil)
        #expect(read(100, plugged: true, charged: true) == nil)
        read(100)
        // The notice about the cable already says that the battery is full
        #expect(read(100, plugged: true, charged: true) == .pluggedIn)
        #expect(read(100, plugged: true, charged: true) == nil)
    }

    @Test mutating func aLimitSetInMacOSCountsAsFull() {
        read(70, plugged: true)
        #expect(read(80, plugged: true, charged: true) == .charged)
    }

    @Test mutating func lowPowerModeIsNewsOnlyWhenItDidNotComeWithTheCable() {
        read(50)
        #expect(read(50, lowPower: true) == .lowPowerOn)
        #expect(read(50) == .lowPowerOff)
        #expect(read(50, plugged: true) == .pluggedIn)
        #expect(read(50, plugged: true, lowPower: true, after: 1) == nil)
        #expect(read(50, plugged: true, after: 10) == .lowPowerOff)
    }

    @Test mutating func saysNothingWhenItIsOffButKeepsTrack() {
        read(21)
        settings.isOn = false
        #expect(read(20) == nil)
        settings.isOn = true
        #expect(read(19) == nil)
    }
}

struct BatteryReadingTests {
    private static var battery: [String: Any] {
        [
            "Type": "InternalBattery", "Is Present": true, "Current Capacity": 29, "Max Capacity": 100,
            "Power Source State": "Battery Power", "Is Charging": false, "Time to Empty": 329, "Time to Full Charge": 0,
        ]
    }

    private static func reading(_ changes: [String: Any] = [:]) -> BatteryReading? {
        BatteryReading(powerSource: battery.merging(changes) { $1 }, isLowPower: false)
    }

    @Test func readsTheBatteryOfTheMac() {
        #expect(Self.reading() == BatteryReading(level: 29, minutes: 329))
        #expect(Self.reading(["Time to Empty": -1])?.minutes == nil)
        let charging = Self.reading(["Power Source State": "AC Power", "Is Charging": true, "Time to Full Charge": 80])
        #expect(charging == BatteryReading(level: 29, isPluggedIn: true, isCharging: true, minutes: 80))
    }

    @Test func aBatteryThatOnlyHoldsItsLevelHasNoTime() {
        let holding = Self.reading(["Power Source State": "AC Power", "Time to Full Charge": 80])
        #expect(holding?.minutes == nil)
        #expect(holding?.isFull == false)
        #expect(Self.reading(["Power Source State": "AC Power", "Is Charged": true])?.isFull == true)
    }

    @Test func countsFromTheLargestValue() {
        #expect(Self.reading(["Current Capacity": 2500, "Max Capacity": 5000])?.level == 50)
        #expect(Self.reading(["Max Capacity": 0]) == nil)
    }

    @Test func leavesOutEverythingElse() {
        #expect(Self.reading(["Type": "UPS"]) == nil)
        #expect(Self.reading(["Is Present": false]) == nil)
        #expect(BatteryReading(powerSource: [:], isLowPower: false) == nil)
    }
}
