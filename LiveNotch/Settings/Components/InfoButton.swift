import LiveNotchCore
import SwiftUI

/// Explains one setting: in words, and with the island itself wherever there is something to see.
struct InfoButton: View {
    @Environment(Localizer.self) private var localizer
    @Environment(AppSettings.self) private var settings
    @Environment(AgentModel.self) private var agents
    @State private var isShown = false
    private let title: LocalizedStringResource
    private let note: LocalizedStringResource
    private let demo: Demo?

    init(_ title: LocalizedStringResource, note: LocalizedStringResource, demo: Demo? = nil) {
        self.title = title
        self.note = note
        self.demo = demo
    }

    var body: some View {
        Button {
            isShown.toggle()
        } label: {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.tertiary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: localizer(note)))
        .popover(isPresented: $isShown, arrowEdge: .top) {
            Explanation(title: title, note: note, demo: demo)
                .environment(settings)
                .environment(agents)
                .localized(by: localizer)
        }
    }
}

struct Explanation: View {
    let title: LocalizedStringResource
    let note: LocalizedStringResource
    let demo: Demo?

    var body: some View {
        if let demo {
            VStack(alignment: .leading, spacing: 10) {
                DemoView(demo: demo, title: title)
                VStack(alignment: .leading, spacing: 4) {
                    LText(title).font(.system(size: 13, weight: .semibold))
                    LText(note).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
            }
            .frame(width: StageView.width, alignment: .leading)
            .padding(12)
        } else {
            LText(note)
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 230, alignment: .leading)
                .padding(12)
        }
    }
}
