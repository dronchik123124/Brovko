import SwiftUI

struct AboutPage: View {
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 84, height: 84)
                .accessibilityHidden(true)
            Text(verbatim: "Live Notch")
                .font(.system(size: 22, weight: .bold))
            LText("Version \(version)")
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 13))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)

        SettingsCard {
            VStack(alignment: .leading, spacing: 10) {
                LText("Free and open source, under the GPL-3.0 license.")
                LText("No accounts, no analytics, no telemetry.")
                LText("Live Notch is an independent project, not affiliated with or endorsed by Anthropic or Apple.")
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 13))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
        }
    }
}
