import LiveNotchCore
import SwiftUI

struct AgentPreviewControls: View {
    @Environment(AgentModel.self) private var agents
    @Environment(AppSettings.self) private var settings

    var body: some View {
        SettingsCard("Preview in the island") {
            if agents.hasLiveRequest {
                StatusRow(text: "Answer the pending request before previewing an animation.")
            } else if settings.isPaused {
                StatusRow(text: "Resume Live Notch to preview animations.")
            } else {
                StatusRow(text: "Choose an action to play it with sample sessions. Click it again to replay.", symbol: "play.circle")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(AgentPreview.allCases, id: \.self) { sample in
                        action(sample)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
                RowDivider()
                HStack {
                    Toggle(isOn: Binding(
                        get: { agents.previewDisplay == .card },
                        set: { show in
                            agents.previewDisplay = show ? .card : .compact
                            if let sample = agents.preview { agents.play(sample) }
                        }
                    )) { LText("Show card") }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    Spacer()
                    Button { agents.play(nil) } label: { LText("Stop preview") }
                        .disabled(agents.preview == nil)
                }
                .padding(10)
            }
        }
        .onDisappear { agents.play(nil) }
    }

    private func action(_ sample: AgentPreview) -> some View {
        let selected = sample == agents.preview
        return Button { agents.play(sample) } label: {
            HStack(spacing: 4) {
                Image(systemName: sample.symbol).imageScale(.small).frame(width: 16)
                LText(sample.title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .font(.system(size: 12, weight: .medium))
            .frame(maxWidth: .infinity, minHeight: 32)
            .foregroundStyle(selected ? Color.white : .primary)
            .background(selected ? Color.accentColor : .primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private extension AgentPreview {
    var title: LocalizedStringResource {
        switch self {
        case .pose(.enter): "Arrival"
        case .pose(.sit): "At rest"
        case .pose(.think): "Thinking"
        case .pose(.sniff): "Reading"
        case .pose(.dig): "Editing"
        case .pose(.run): "Command"
        case .pose(.look): "Web search"
        case .pose(.work): "Other tool"
        case .pose(.ask): "Permission"
        case .pose(.wait): "Waiting"
        case .pose(.done): "Done"
        case .pose(.ball): "Idle"
        case .pose(.fail): "Error"
        case .pose(.halt): "Stopped"
        case .pose(.sleep): "Asleep"
        case .pose(.leave): "Bye"
        case .question: "Question"
        case .helpers: "Subagents"
        }
    }

    var symbol: String {
        switch self {
        case .pose(.enter): "arrow.up.to.line"
        case .pose(.wait): "clock"
        case .pose(.ball): "hourglass"
        case .question: "questionmark.bubble"
        case .helpers: "person.2.fill"
        default: sessions(at: 0).first?.symbol ?? "play"
        }
    }
}
