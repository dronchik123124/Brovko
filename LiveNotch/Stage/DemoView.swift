import LiveNotchCore
import SwiftUI

/// The stage with one demonstration, from the moment somebody looks at it.
struct DemoView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AgentModel.self) private var agents
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var player: StagePlayer?
    let demo: Demo
    let title: LocalizedStringResource

    var body: some View {
        ZStack {
            if let player { StageView(player: player, title: title) }
        }
        .onAppear {
            guard player == nil else { return }
            let player = StagePlayer(demo, settings: settings, characters: agents.characters, reduceMotion: reduceMotion)
            self.player = player
            player.play()
        }
        .onDisappear {
            player?.stop()
            player?.island.stop()
            player = nil
        }
    }
}
