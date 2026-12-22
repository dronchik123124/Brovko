extension IslandState {
    mutating func fire(_ timer: IslandTimer, rules: IslandRules) -> [IslandEffect] {
        switch timer {
        case .close:
            guard !isPointerInside, !isPreview, openness != .closed else { return [] }
            let wasOpen = openness == .open
            canReopen = wasOpen
            return close() + (wasOpen ? [.startTimer(.reopen, rules.reopenWindow)] : [])
        case .reopen:
            canReopen = false
            return []
        case .openOnHover:
            guard openness == .hovered, isPointerInside else { return [] }
            return open()
        case .overlay:
            return nextOverlay()
        case .calmDown:
            if attention == .calling { attention = .waiting }
            return []
        case .endPreview:
            guard isPreview else { return [] }
            return close()
        }
    }

    mutating func play(_ preview: IslandEvent.Preview, rules: IslandRules) -> [IslandEffect] {
        guard !isPaused, !isConcealed, !isPointerInside, openness == .closed || isPreview else { return [] }
        let effects = preview == .open ? open() : []
        openness = preview == .open ? .open : .hovered
        isPreview = true
        return effects + [.cancelTimer(.close), .startTimer(.endPreview, rules.previewDuration)]
    }

    mutating func hide(paused: Bool, concealed: Bool) -> [IslandEffect] {
        let isHiding = (paused && !isPaused) || (concealed && !isConcealed)
        isPaused = paused
        isConcealed = concealed
        guard isHiding else { return [] }
        var effects = close()
        canReopen = false
        // Nobody follows the pointer on a hidden island, so it has to enter again afterwards
        isPointerInside = false
        effects += [.cancelTimer(.close), .cancelTimer(.openOnHover), .cancelTimer(.reopen)]
        waitingOverlay = nil
        if paused || overlay?.isHUD != true {
            overlay = nil
            effects.append(.cancelTimer(.overlay))
        }
        return effects
    }
}
