import LiveNotchCore
import Foundation
import notify

/// The charge of everything that is connected, as far as macOS knows it.
@MainActor
final class BatteryList {
    var changed: () -> Void = {}
    private var tokens: [Int32] = []

    static var all: [DeviceSighting] { DeviceSighting.batteries(AccessoryBatteries.all) }

    func start() {
        guard tokens.isEmpty else { return }
        for name in AccessoryBatteries.changes {
            var token = NOTIFY_TOKEN_INVALID
            let status = notify_register_dispatch(name, &token, .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.changed() }
            }
            if status == NOTIFY_STATUS_OK { tokens.append(token) }
        }
    }

    func stop() {
        tokens.forEach { notify_cancel($0) }
        tokens = []
    }
}
