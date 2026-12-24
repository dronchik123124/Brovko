import LiveNotchCore
import SwiftUI

struct AgentSessionsPage: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AgentModel.self) private var agents
    @Environment(HookConnection.self) private var connection

    var body: some View {
        @Bindable var settings = settings
        let isOn = settings.preferences.agents.isOn

        SettingsCard {
            ToggleRow(
                "Agent Sessions",
                note: "Shows the status of your Claude Code sessions: what they do, and when one of them waits for you.",
                demo: .sessions, isOn: $settings.preferences.agents.isOn
            )
        }
        .task { connection.check() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in connection.check() }
        // The hooks stay in the settings of Claude Code when this is off, so the way to take them out stays too
        if isOn || connection.isConnected { ConnectionCard(isOn: isOn) }
        if isOn {
            news($settings.preferences.agents)
            look($settings.preferences.agents)
            AgentPreviewControls()
        }
    }

    private func news(_ agents: Binding<AgentSettings>) -> some View {
        SettingsCard("News under the island") {
            ToggleRow("Needs your permission", note: "The closed island grows for a moment and says which session it is.", demo: .sessionAsks, isOn: agents.peeksRequests)
            RowDivider()
            ToggleRow("Finished", note: "Tells that Claude is done and the answer waits for you.", demo: .sessionDone, isOn: agents.peeksResults)
            RowDivider()
            ToggleRow(
                "Stopped by an error", note: "Tells that a session could not go on, and why if Claude Code says it.",
                demo: .sessionFails, isOn: agents.peeksFailures
            )
            RowDivider()
            ToggleRow("Sound when a session waits for you", isOn: Binding(
                get: { agents.wrappedValue.soundsRequests },
                set: { isOn in
                    agents.wrappedValue.soundsRequests = isOn
                    if isOn { AgentSound.play() }
                }
            ))
        }
    }

    private func look(_ settings: Binding<AgentSettings>) -> some View {
        SettingsCard("Look") {
            SliderRow(
                "Show the result",
                note: "Then the session waits for you for 30 seconds, sleeps for 30 more, and the island hides. If you are away from the Mac, the result waits for you.",
                demo: .sessionLeaves, value: settings.idleDuration, in: AgentSettings.idleRange, step: 1, dots: 8,
                text: "\(Int(settings.wrappedValue.idleDuration)) s"
            )
            RowDivider()
            SliderRow(
                "Stay in the card", note: "After the island has hidden, click the notch to find the session in the card, or swipe right on the notch to bring the small island back.",
                demo: .sessionReturns, value: settings.stay, in: AgentSettings.stayRange, step: 1, dots: 7,
                text: "\(Int(settings.wrappedValue.stay)) min"
            )
            RowDivider()
            ToggleRow("Project names", note: "Turn them off when other people can see your screen.", demo: .projectNames, isOn: settings.showsProjects)
            RowDivider()
            ToggleRow("Mini characters", note: "One for each subagent, three at most.", demo: .helpers, isOn: settings.showsPuppies)
            RowDivider()
            ToggleRow("Step of the plan", note: "The card says which step of its plan Claude is on, such as 2 of 3. Without a plan there is nothing to show.", demo: .plan, isOn: settings.showsStep)
            RowDivider()
            characters(settings.character)
        }
    }

    private func characters(_ chosen: Binding<String>) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(agents.characters.filter { $0.id != "dog" }) { sheet in
                // The name comes from the drawing itself, so there is nothing to translate
                ChoiceTile("\(sheet.set.name)", isChosen: agents.character === sheet) {
                    chosen.wrappedValue = sheet.id
                } picture: {
                    Sprite(sheet: sheet, steps: sheet.set.steps(for: .sit), side: 48)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black)
                }
            }
            VStack(spacing: 6) {
                Image("CodexPreview")
                    .resizable()
                    .interpolation(.none)
                    .frame(width: 48, height: 48)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.black, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .padding(3.5)
                HStack(spacing: 4) {
                    Text(verbatim: "Codex").font(.system(size: 12))
                    LText("Soon")
                        .font(.system(size: 9, weight: .semibold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .overlay { Capsule().strokeBorder(.primary.opacity(0.3)) }
                }
                .foregroundStyle(.secondary)
                .fixedSize()
            }
            .accessibilityElement(children: .combine)
        }
        .padding(10)
    }
}

/// Nothing is written into the settings of Claude Code before the person has seen it and agreed.
private struct ConnectionCard: View {
    let isOn: Bool

    @Environment(HookConnection.self) private var connection

    var body: some View {
        SettingsCard("Connection") {
            if !isOn {
                StatusRow(text: "Claude Code still reports to Live Notch, but nothing is shown while this is off.") { disconnect }
            } else if let preview = connection.preview {
                ConnectionAgreement(preview: preview)
            } else {
                status
            }
            if connection.hasFailed {
                RowDivider()
                StatusRow(text: "The settings of Claude Code could not be changed. They are as they were.", isTrouble: true)
            }
            if isOn { details }
        }
    }

    private var disconnect: some View { Button(action: connection.disconnect) { LText("Disconnect") } }

    @ViewBuilder
    private var details: some View {
        if connection.areHooksOff {
            RowDivider()
            StatusRow(text: "Hooks are turned off in the settings of Claude Code, so it reports nothing.", isTrouble: true)
        }
        if connection.state == .connected, let version = connection.oldVersion {
            RowDivider()
            StatusRow(text: "Claude Code \(version.description) does not report when you press Esc. The character may look busy for a while then.")
        }
        RowDivider()
        StatusRow(
            text: "Live Notch learns the name of the project folder, what happens, the name of the tool, the number of the step in Claude's plan and the app the session runs in. Your prompts, commands, files and the answers are dropped at once and go nowhere.",
            symbol: "lock.fill"
        )
    }

    @ViewBuilder
    private var status: some View {
        switch connection.state {
        case .unknown: EmptyView()
        case .missing: StatusRow(text: "Claude Code was not found on this Mac.")
        case .disconnected:
            StatusRow(text: "Claude Code does not report to Live Notch yet.") { Button(action: connection.prepare) { LText("Connect") } }
        case .connected:
            StatusRow(text: "Connected. A session appears with its next event.", symbol: "checkmark.circle.fill") { disconnect }
        case .outdated:
            StatusRow(text: "Connected, but Claude Code can report more or differently now.", isTrouble: true) {
                Button(action: connection.prepare) { LText("Update") }
                disconnect
            }
        case .unreadable:
            StatusRow(text: "Live Notch does not understand the file ~/.claude/settings.json and will not touch it. It may have a mistake in it.", isTrouble: true) {
                Button(action: connection.check) { LText("Try again") }
            }
        }
    }
}

/// Shows what exactly will be written into the settings of Claude Code, before anything is.
struct ConnectionAgreement: View {
    @Environment(HookConnection.self) private var connection
    let preview: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LText("This will be added to ~/.claude/settings.json. The rest of the file stays as it is, and a copy of it is kept.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView([.vertical, .horizontal]) {
                Text(verbatim: preview)
                    .font(.system(size: 10, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize()
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 220)
            .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            HStack {
                Spacer()
                Button(action: connection.cancel) { LText("Cancel") }
                Button(action: connection.connect) { LText("Add") }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(12)
    }
}
