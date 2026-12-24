import LiveNotchCore
import SwiftUI

/// The closed island while a session goes on: the character on the left of the camera, what it is about on the right.
struct AgentCompact: View {
    @Environment(IslandContent.self) private var content
    @Environment(AgentModel.self) private var agents
    @Environment(Localizer.self) private var localizer

    var body: some View {
        // The news are about one session, and the picture has to be about the same one
        if let session = content.line == .agentSessions ? agents.news ?? agents.front : agents.front {
            HStack(spacing: 0) {
                AgentSprite(session: session, side: 24).frame(maxWidth: .infinity)
                Color.clear.frame(width: content.camera.width)
                AgentMark(session: session, showsPuppies: agents.settings.showsPuppies, size: 13).frame(maxWidth: .infinity)
            }
            .frame(height: content.camera.height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(agents.name(of: session, in: localizer)), \(localizer(session.status))"))
        }
    }
}

struct AgentSprite: View {
    @Environment(AgentModel.self) private var agents
    let session: AgentSession
    let side: CGFloat

    var body: some View {
        if let sheet = agents.character {
            Sprite(sheet: sheet, steps: sheet.set.steps(for: agents.preview?.pose ?? session.pose), since: session.since, side: side)
        } else {
            Color.clear.frame(width: side, height: side)
        }
    }
}

/// A small sign of the state, or the puppies while subagents work.
private struct AgentMark: View {
    let session: AgentSession
    let showsPuppies: Bool
    let size: CGFloat

    var body: some View {
        if showsPuppies, session.helperCount > 0, session.isBusy, session.activity != .asking {
            Puppies(count: session.helperCount, side: 12)
        } else {
            Image(systemName: session.symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(session.tint)
                .scaleEffect(session.activity == .ready ? 0.5 : 1)
        }
    }
}

struct Puppies: View {
    static let most = 3
    @Environment(AgentModel.self) private var agents
    let count: Int
    let side: CGFloat

    var body: some View {
        if let sheet = agents.character, !sheet.set.puppySteps.isEmpty {
            HStack(spacing: 0) {
                ForEach(0..<min(count, Self.most), id: \.self) { index in
                    // Each starts a little later, or they would hop like one
                    Sprite(sheet: sheet, steps: sheet.set.puppySteps, since: Double(index) * 0.7, side: side)
                }
            }
        }
    }
}

/// What has just happened in a session, under the closed island.
struct AgentLine: View {
    @Environment(AgentModel.self) private var agents
    @Environment(Localizer.self) private var localizer

    var body: some View {
        if let session = agents.news {
            (Text(verbatim: agents.name(of: session, in: localizer)).fontWeight(.semibold) + details(session))
                .font(.system(size: 12))
                .lineLimit(1)
                .padding(.horizontal, 20)
                .padding(.bottom, 5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func details(_ session: AgentSession) -> Text {
        let tool = session.toolName.map { ": " + $0 } ?? ""
        return Text(verbatim: "\u{2002}" + localizer(session.headline) + tool).fontWeight(.medium).foregroundStyle(.white.opacity(0.6))
    }
}

extension AgentModel {
    func name(of session: AgentSession, in localizer: Localizer) -> String {
        settings.showsProjects && !session.project.isEmpty ? session.project : localizer("Session")
    }
}
