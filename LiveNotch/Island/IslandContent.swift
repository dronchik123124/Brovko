import LiveNotchCore
import CoreGraphics
import Observation

/// What the views inside the island show. It remembers the last content until it has faded out:
/// the state forgets a volume change at once, but the bar is still on screen for a few frames.
@MainActor
@Observable
final class IslandContent {
    private(set) var compact: ActivityKind?
    private(set) var overlay: Overlay?
    /// The indicator or the notice under the open card.
    private(set) var row: Overlay?
    /// Whose news a peek writes under the compact content.
    private(set) var line: ActivityKind?
    private(set) var page: CardPage?
    private(set) var cardSize = CGSize.zero
    /// Everything the open card can turn to.
    private(set) var pages: [CardPage] = []
    /// A session waits for an answer.
    private(set) var isAwaited = false
    private(set) var camera = CGSize.zero
    private(set) var level = 0.0
    private(set) var stretch = 0.0
    var looks: [HUD.Kind: IndicatorLook] = [:]

    /// Something in the card is being dragged, and the pointer may leave the card with it.
    @ObservationIgnored var isHeld = false {
        didSet { if isHeld != oldValue { heldChanged() } }
    }

    @ObservationIgnored var heldChanged: () -> Void = {}
    @ObservationIgnored var clicked: () -> Void = {}
    @ObservationIgnored var turn: (CardPage) -> Void = { _ in }
    @ObservationIgnored var close: () -> Void = {}
    @ObservationIgnored var openSettings: () -> Void = {}

    func show(_ state: IslandState, in layout: IslandLayout, rules: IslandRules) {
        if camera != layout.camera { camera = layout.camera }
        if layout.line != nil, case .peek(let kind) = state.overlay { line = kind }
        switch layout.content {
        case .none: break
        case .compact: compact = state.compactActivity
        case .overlay: overlay = state.overlay
        case .card:
            if cardSize != layout.contentFrame.size { cardSize = layout.contentFrame.size }
            if page != state.cardPage { page = state.cardPage }
            let all = state.cardPages(rules)
            if pages != all { pages = all }
            if isAwaited != (state.attention != .none) { isAwaited.toggle() }
            if layout.row != nil { row = state.overlay }
        }
    }

    func look(of hud: HUD) -> IndicatorLook {
        looks[hud.kind] ?? Preferences().indicator(hud.kind).look
    }

    func follow(_ frame: IslandFrame) {
        if level != frame.level { level = frame.level }
        if stretch != frame.stretch { stretch = frame.stretch }
    }

    /// Drops everything nobody can see, so that a clock or a wave does not run behind a closed island.
    func forgetHidden(in layout: IslandLayout) {
        if layout.content != .compact, compact != nil { compact = nil }
        if layout.content != .overlay, overlay != nil { overlay = nil }
        if layout.row == nil, row != nil { row = nil }
        if layout.line == nil, line != nil { line = nil }
        if layout.content != .card, page != nil { page = nil }
    }
}
