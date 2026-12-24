import SwiftUI

struct LoginRow: View {
    @State private var isOn = LoginItem.isOn
    @State private var waitsForApproval = LoginItem.needsApproval

    var body: some View {
        ToggleRow("Launch at login", isOn: $isOn)
            .onChange(of: isOn) { _, isOn in
                guard isOn != LoginItem.isOn else { return }
                LoginItem.turn(on: isOn)
                read()
            }
            // System Settings can change it as well
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in read() }
        if waitsForApproval {
            SettingsRow("macOS is waiting for your approval") {
                Button(action: LoginItem.openSystemSettings) { LText("Open") }
            }
            .foregroundStyle(.secondary)
        }
    }

    private func read() {
        isOn = LoginItem.isOn
        waitsForApproval = LoginItem.needsApproval
    }
}
