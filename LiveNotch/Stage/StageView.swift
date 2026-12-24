import LiveNotchCore
import SwiftUI

/// The top of a MacBook with the island on it, and under it whatever the hands do: the trackpad, a key or a switch.
struct StageView: View {
    static let width: CGFloat = 316
    private static let height: CGFloat = 154
    private static let bezel: CGFloat = 5

    let player: StagePlayer
    /// Stands next to the drawn switch, the way it does in the settings.
    let title: LocalizedStringResource

    private var isWide: Bool { player.script.rules.idle == .duo }
    private var scale: CGFloat { isWide ? 0.6 : 0.72 }

    var body: some View {
        VStack(spacing: 0) {
            screen
            if player.script.hasDeck { StageDeck(player: player, title: title) }
        }
        .frame(width: Self.width)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(.primary.opacity(0.14)) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var screen: some View {
        ZStack(alignment: .top) {
            StageDesktop(player: player, scale: scale)
            StageIslandView(island: player.island, scale: scale)
            if player.script.hasPointer { pointer }
        }
        .frame(width: Self.width - 2 * Self.bezel, height: Self.height - Self.bezel)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9, style: .continuous))
        .padding([.top, .horizontal], Self.bezel)
        .background(.black)
    }

    private var pointer: some View {
        Image(nsImage: NSCursor.arrow.image)
            .scaleEffect(player.isPressed ? 0.84 : 1)
            .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
            .offset(pointerOffset)
    }

    private var pointerOffset: CGSize {
        switch player.place {
        case .away: CGSize(width: 112, height: 112)
        case .notch: CGSize(width: 26, height: 9)
        case .card: CGSize(width: 62, height: 88)
        }
    }
}

extension DemoScript {
    var hasDeck: Bool { hasFingers || key != nil || toggle != nil }
}

extension StagePlayer {
    /// - Parameter real: the settings and the characters of the person.
    convenience init(_ demo: Demo, settings: AppSettings, characters: [SpriteSheet], reduceMotion: Bool) {
        let script = demo.script
        let island = StageIsland(
            like: settings, characters: characters, rules: script.rules, hasNotch: script.toggle != .drawnNotch, reduceMotion: reduceMotion
        )
        // Something that moves for ever is not what a person with Reduce Motion wants to look at
        self.init(script, island: island, playsOnce: reduceMotion)
    }
}
