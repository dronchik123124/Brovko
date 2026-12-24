import LiveNotchCore
import Foundation
import Observation

/// What the island shows about the sessions. All screens share it.
@MainActor
@Observable
final class AgentModel {
    /// The most important one comes first.
    private(set) var sessions: [AgentSession] = []
    /// The one beside the camera. The last of them stays while the island closes over it.
    private(set) var front: AgentSession?
    /// The session that a peek tells about. It may not be the most important one.
    var news: AgentSession?
    var settings = AgentSettings()
    var preview: AgentPreview?
    var hasLiveRequest = false
    @ObservationIgnored var play: (AgentPreview?) -> Void = { _ in }
    var previewDisplay = AgentPreview.Display.compact
    var characters: [SpriteSheet] = []
    /// The sessions whose window can be brought forward.
    var reachable: Set<String> = []

    @ObservationIgnored var recall: () -> Void = {}
    @ObservationIgnored var focus: (AgentSession) -> Void = { _ in }

    var lead: AgentSession? { sessions.first }
    var character: SpriteSheet? { characters.first { $0.id == settings.character } ?? characters.first }

    /// The card keeps its last sessions while it closes too.
    func follow(_ sessions: [AgentSession]) {
        if !sessions.isEmpty, sessions != self.sessions { self.sessions = sessions }
        if let front = sessions.first(where: { !$0.isCardOnly }), front != self.front { self.front = front }
    }
}
