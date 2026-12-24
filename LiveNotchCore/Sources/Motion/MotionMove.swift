extension Motion.Move {
    /// Which movement takes the island from one state to another.
    public init(from old: IslandState, to new: IslandState) {
        let before = old.phase
        let after = new.phase
        let overlays: Set<IslandPhase> = [.hud, .peek]

        let hadRow = old.overlay.map { !$0.isPeek } == true
        let hasRow = new.overlay.map { !$0.isPeek } == true

        if before == .expanded, after == .expanded, hadRow != hasRow {
            self = hasRow ? .hudIn : .hudOut
        } else if after == .expanded {
            self = .open
        } else if before == .expanded {
            self = .close
        } else if overlays.contains(after) {
            self = .hudIn
        } else if overlays.contains(before) {
            self = .hudOut
        } else if (before == .compact) != (after == .compact) {
            // Whoever swipes, pauses or covers the island expects it to go at once
            let isSentAway = !new.tucked.isSubset(of: old.tucked) || new.isPaused || new.isConcealed || (new.isHushed && !old.isHushed)
            self = after == .compact ? .hudIn : isSentAway ? .hudOut : .leave
        } else {
            self = new.isRaised ? .hoverIn : .hoverOut
        }
    }
}
