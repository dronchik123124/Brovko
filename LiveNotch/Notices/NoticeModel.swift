import LiveNotchCore
import Observation
import QuartzCore

/// What the short notices about the battery and the devices are about. The numbers go on changing while a notice is on screen.
@MainActor
@Observable
final class NoticeModel {
    struct Battery {
        var news: BatteryNews
        var reading: BatteryReading
    }

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored let sheets = DeviceSheets()
    @ObservationIgnored private var turnBegan: Double?

    var battery: Battery?
    private(set) var device: DeviceNews?
    var focusNews: FocusNews?
    var event: CalendarNews?
    /// The Focus that is on right now.
    var focus: FocusMode?
    /// Below these the pictures turn red.
    var lowBattery = BatterySettings().lowLevel
    var lowDevice = DeviceSettings().lowLevel

    init(settings: AppSettings) { self.settings = settings }

    func tell(_ news: DeviceNews) {
        device = news
        turnBegan = nil
    }

    /// The numbers of a device that has already been told about.
    func update(_ device: Device) { self.device = self.device?.about(device) }

    /// What the device on the notice looks like, unless the person prefers symbols.
    var deviceSheet: DeviceSheet? {
        guard settings.preferences.devices.style == .model, let device else { return nil }
        return sheets[device.device.kind]
    }

    /// When the device begins to turn. The first picture on screen starts the clock, because a notice may have to wait
    /// for another one. A card that opens a moment later goes on from the same place.
    var turnStart: Double {
        if let turnBegan { return turnBegan }
        let start = CACurrentMediaTime() + Motion.turnDelay
        turnBegan = start
        return start
    }

    var showsEventTitles: Bool { settings.preferences.calendar.showsTitles }
    var showsFocusName: Bool { settings.preferences.focus.showsName }

    /// A bed or a car says as much as the name, so without the name every Focus is a moon.
    func symbol(for mode: FocusMode) -> String { (showsFocusName ? mode.kind : .doNotDisturb).symbol }

    /// The Focus that takes the place of the wave, if the person wants that.
    var focusOverWave: FocusMode? {
        let wanted = settings.preferences.focus
        return wanted.isOn && wanted.replacesWave ? focus : nil
    }
}
