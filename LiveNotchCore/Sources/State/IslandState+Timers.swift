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
            return open(rules)
        case .overlay:
            return nextOverlay()
        case .calmDown:
            if attention == .calling { attention = .waiting }
            return []
        case .pulse:
            return pulse(rules)
        case .endPreview:
            guard isPreview else { return [] }
            return close()
        }
    }

    mutating func play(_ preview: IslandEvent.Preview, rules: IslandRules) -> [IslandEffect] {
        guard !isPaused, !isConcealed, !isPointerInside, openness == .closed || isPreview else { return [] }
        let effects = preview == .open ? open(rules) : []
        openness = preview == .open ? .open : .hovered
        isPreview = true
        return effects + [.cancelTimer(.close), .startTimer(.endPreview, rules.previewDuration)]
    }

    mutating func hide(paused: Bool, concealed: Bool, briefly: Bool) -> [IslandEffect] {
        let isHiding = (paused && !isPaused) || (concealed && !isConcealed)
        isPaused = paused
        isConcealed = concealed
        keepsNews = concealed && briefly
        guard paused || concealed else {
            let hasNews = waitingPeek != nil || waitingAlert != nil
            return overlay == nil && hasNews ? nextOverlay() : []
        }
        var effects: [IslandEffect] = []
        if isHiding {
            effects = close()
            canReopen = false
            // Nobody follows the pointer on a hidden island, so it has to enter again afterwards
            isPointerInside = false
            effects += [.cancelTimer(.close), .cancelTimer(.openOnHover), .cancelTimer(.reopen)]
            if paused || overlay?.isHUD != true {
                if let overlay { wait(with: overlay, seconds: overlaySeconds) }
                overlay = nil
                effects.append(.cancelTimer(.overlay))
            }
        }
        if paused || !keepsNews {
            waitingPeek = nil
            waitingAlert = nil
        }
        return effects
    }

    mutating func watch(_ isVideoThere: Bool) -> [IslandEffect] {
        guard isVideoThere != isOverVideo else { return [] }
        isOverVideo = isVideoThere
        isRecalled = false
        // It only tells the name of the video
        return isVideoThere ? endPeek(of: .nowPlaying) : []
    }
}
