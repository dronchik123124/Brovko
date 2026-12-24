import BrovkoCore
import CoreGraphics
import Observation

/// What the views inside the island show. It remembers the last content until it has faded out:
/// the state forgets a volume change at once, but the bar is still on screen for a few frames.
@MainActor
@Observable
final class IslandContent {
    private(set) var compact: ActivityKind?
    private(set) var overlay: Overlay?
    /// The indicator under the open card.
    private(set) var row: HUD?
    private(set) var isCardShown = false
    private(set) var cardActivity: ActivityKind?
    private(set) var camera = CGSize.zero
    private(set) var level = 0.0
    private(set) var stretch = 0.0
    var looks: [HUD.Kind: IndicatorLook] = [:]

    @ObservationIgnored var clicked: () -> Void = {}
    @ObservationIgnored var openSettings: () -> Void = {}

    func show(_ state: IslandState, in layout: IslandLayout) {
        if camera != layout.camera { camera = layout.camera }
        switch layout.content {
        case .none: break
        case .compact: compact = state.visibleActivity
        case .overlay: overlay = state.overlay
        case .card:
            isCardShown = true
            cardActivity = if case .activity(let kind) = state.cardPage { kind } else { nil }
            if case .hud(let hud) = state.overlay { row = hud }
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
        if layout.content != .card, isCardShown {
            isCardShown = false
            cardActivity = nil
        }
    }
}
