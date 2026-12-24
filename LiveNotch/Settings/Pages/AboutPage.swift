import LiveNotchCore
import SwiftUI

struct AboutPage: View {
    @Environment(Localizer.self) private var localizer
    @Environment(IntroductionWindow.self) private var introduction
    @State private var document: DocumentSheet.Document?

    var body: some View {
        header
        UpdateCard()
        help
        privacy
        source
            .sheet(item: $document) { DocumentSheet(document: $0).localized(by: localizer) }
        footer
    }

    private var header: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 92, height: 92)
                .accessibilityHidden(true)
            Text(verbatim: "Live Notch")
                .font(.system(size: 24, weight: .bold))
            LText("Version \(AppInfo.version)")
                .foregroundStyle(.secondary)
            LText("The notch of your MacBook, finally doing something useful.")
                .font(.system(size: 14, weight: .medium))
                .padding(.top, 8)
            VStack(spacing: 8) {
                LText("Live Notch turns the black gap at the top of the screen into a small island. It shows the music that plays, the volume and the brightness, the battery, your next event and what your Claude Code sessions are busy with. When there is nothing to say, it stays out of the way.")
                LText("It is a native app written in Swift. Its movements behave like real springs, any of them can be caught halfway, and it never takes the keyboard away while you type.")
            }
            .foregroundStyle(.secondary)
            .padding(.top, 2)
        }
        .font(.system(size: 13))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.horizontal, 6)
        .padding(.bottom, 4)
    }

    private var help: some View {
        SettingsCard("Help") {
            LinkRow("Introduction", symbol: "hand.wave.fill") { introduction.show() }
            RowDivider()
            LinkRow("Guide", symbol: "book.fill", to: Repository.guide(language: localizer.language))
            RowDivider()
            LinkRow("Report a problem", symbol: "ladybug.fill", to: Repository.form(.bug))
            RowDivider()
            LinkRow("Suggest an idea", symbol: "lightbulb.fill", to: Repository.form(.idea))
            RowDivider()
            SettingsRow(
                "Details for a report",
                note: "The versions of Live Notch and macOS, the model of this Mac and the size of its displays. No names and no serial numbers."
            ) {
                CopyButton { AppInfo.details(language: localizer.language) }
            }
        }
    }

    private var privacy: some View {
        SettingsCard("Privacy") {
            Paragraphs {
                LText("No accounts, no analytics, no telemetry.")
                    .fontWeight(.medium)
                LText("Live Notch goes online in two cases only: to ask GitHub about a new version, if you let it, and to get a cover from Spotify when it talks to Spotify directly.")
                    .foregroundStyle(.secondary)
                LText("Your music, calendar, devices and sessions never leave this Mac.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var source: some View {
        SettingsCard("Open source") {
            Paragraphs {
                LText("Free and open source, under the GPL-3.0 license.")
                    .fontWeight(.medium)
                LText("Anybody can read the code, change it and share it on the same terms.")
                    .foregroundStyle(.secondary)
            }
            RowDivider()
            LinkRow("Source code", symbol: "chevron.left.forwardslash.chevron.right", to: Repository.page)
            RowDivider()
            LinkRow("License", symbol: "doc.text.fill") { document = .license }
            RowDivider()
            LinkRow("Work of other people", symbol: "person.2.fill") { document = .notices }
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text(verbatim: AppInfo.copyright)
            LText("Live Notch is an independent project, not affiliated with or endorsed by Anthropic or Apple.")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }
}

private struct UpdateCard: View {
    @Environment(AppSettings.self) private var settings
    @Environment(UpdateCenter.self) private var updates
    @Environment(Localizer.self) private var localizer

    var body: some View {
        @Bindable var settings = settings

        SettingsCard("Updates") {
            if let newer = updates.newer {
                StatusRow(text: "Version \(newer.version.description) is out.", symbol: "arrow.down.circle.fill") {
                    Button { NSWorkspace.shared.open(newer.page) } label: { LText("Download") }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                StatusRow(text: status, symbol: isCurrent ? "checkmark.circle.fill" : "info.circle", isTrouble: updates.hasFailed) {
                    Button { Task { await updates.check() } } label: { LText("Check") }
                        .disabled(updates.isAsking)
                }
            }
            RowDivider()
            ToggleRow(
                "Check automatically",
                note: "Once a day Live Notch asks GitHub for the number of the newest version. It sends nothing about you or this Mac and never installs anything by itself.",
                isOn: $settings.preferences.updates.isAutomatic
            )
            RowDivider()
            LinkRow("What is new", symbol: "list.star", to: Repository.releases)
        }
    }

    private var isCurrent: Bool { updates.memory.checkedAt != nil && !updates.isAsking && !updates.hasFailed }

    private var status: LocalizedStringResource {
        if updates.isAsking { return "Checking..." }
        if updates.hasFailed { return "GitHub did not answer. Check the network and try again." }
        guard let time = updates.memory.checkedAt else { return "Live Notch has not looked for a new version yet." }
        let style = Date.FormatStyle(date: .abbreviated, time: .shortened, locale: localizer.locale)
        return "You have the latest version. Last checked \(Date(timeIntervalSince1970: time).formatted(style))."
    }
}

private struct Paragraphs<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content }
            .font(.system(size: 13))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
    }
}

/// Says for a moment that the text is on the clipboard, because nothing else on the screen changes.
private struct CopyButton: View {
    let text: () -> String
    @State private var copies = 0
    @State private var isDone = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text(), forType: .string)
            copies += 1
        } label: {
            // Both words keep their place, so the button does not change its width
            ZStack {
                LText("Copy").opacity(isDone ? 0 : 1)
                LText("Copied").opacity(isDone ? 1 : 0)
            }
        }
        .task(id: copies) {
            guard copies > 0 else { return }
            isDone = true
            guard (try? await Task.sleep(for: .seconds(1.6))) != nil else { return }
            isDone = false
        }
    }
}
