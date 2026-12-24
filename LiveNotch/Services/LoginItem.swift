import ServiceManagement

/// Launch at login. The system owns this switch, so its state is read every time and never saved.
@MainActor
enum LoginItem {
    /// Counts as on while macOS waits for approval, otherwise it could not be turned off again from here.
    static var isOn: Bool { SMAppService.mainApp.status == .enabled || needsApproval }
    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    static func turn(on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            Log.app.error("Launch at login did not change: \(error.localizedDescription, privacy: .public)")
        }
        if needsApproval { openSystemSettings() }
    }

    static func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
