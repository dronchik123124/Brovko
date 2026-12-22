extension Motion.Move {
    /// Which movement takes the island from one state to another.
    public init(from old: IslandState, to new: IslandState) {
        let before = old.phase
        let after = new.phase
        let overlays: Set<IslandPhase> = [.hud, .peek]

        let hadIndicator = old.overlay?.isHUD == true
        let hasIndicator = new.overlay?.isHUD == true

        if before == .expanded, after == .expanded, hadIndicator != hasIndicator {
            self = hasIndicator ? .hudIn : .hudOut
        } else if after == .expanded {
            self = .open
        } else if before == .expanded {
            self = .close
        } else if overlays.contains(after) {
            self = .hudIn
        } else if overlays.contains(before) {
            self = .hudOut
        } else if (before == .compact) != (after == .compact) {
            self = after == .compact ? .hudIn : .hudOut
        } else {
            self = new.isRaised ? .hoverIn : .hoverOut
        }
    }
}
