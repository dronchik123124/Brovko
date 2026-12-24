extension IslandState {
    mutating func handlePointer(_ event: IslandEvent, rules: IslandRules) -> [IslandEffect] {
        if event == .pointerExited { isPointerInside = false }
        guard !isPaused, !isConcealed else { return [] }

        switch event {
        case .pointerEntered:
            isPointerInside = true
            var effects: [IslandEffect] = [.cancelTimer(.close)]
            if isPreview {
                isPreview = false
                effects.append(.cancelTimer(.endPreview))
            }
            if openness == .closed {
                if canReopen {
                    return effects + open(rules)
                }
                openness = .hovered
                effects.append(.haptic(.bump))
            }
            // Also after a quick trip out and back, when the island has not gone down yet
            if openness == .hovered, rules.expandOnHover {
                effects.append(.startTimer(.openOnHover, rules.openOnHoverDelay))
            }
            return effects

        case .pointerExited:
            guard !isPreview else { return [] }
            switch openness {
            case .closed: return []
            case .hovered: return [.cancelTimer(.openOnHover), .startTimer(.close, rules.hoverCloseDelay)]
            case .open: return [.startTimer(.close, rules.cardCloseDelay)]
            }

        case .clicked:
            if openness == .open {
                guard !holdsKeyboard else { return [] }
                holdsKeyboard = true
                return [.takeKeyboard]
            }
            return open(rules)

        case .clickedOutside where agentPreview == .card && isPreview:
            // Clicking another sample in Settings should not close the card between poses.
            return []

        case .clickedOutside, .escapePressed:
            guard openness == .open else { return [] }
            return close()

        case .pagePicked(let page):
            guard openness == .open, cardPages(rules).contains(page) else { return [] }
            _ = turn(to: page)
            return []

        default:
            return []
        }
    }

    /// What the person has turned to also stays in the closed island, if it goes on.
    private mutating func turn(to page: CardPage) -> Bool {
        guard page != openedPage else { return false }
        openedPage = page
        if case .activity(let kind) = page, activities.contains(kind) {
            chosen = kind
            tucked.remove(kind)
        }
        return true
    }

    mutating func open(_ rules: IslandRules) -> [IslandEffect] {
        openedPage = visibleActivity.map(CardPage.activity) ?? cardPages(rules).first ?? .clock
        openness = .open
        canReopen = false
        // The card tells more than the news did, and an alert that waited behind them goes on under it
        return [.cancelTimer(.openOnHover), .cancelTimer(.reopen)] + (overlay?.isPeek == true ? nextOverlay() : [])
    }

    mutating func close() -> [IslandEffect] {
        var effects: [IslandEffect] = []
        if isPreview {
            isPreview = false
            effects.append(.cancelTimer(.endPreview))
        }
        if holdsKeyboard {
            holdsKeyboard = false
            effects.append(.releaseKeyboard)
        }
        openness = .closed
        openedPage = .clock
        return effects
    }

    mutating func swipe(_ direction: SwipeDirection, rules: IslandRules) -> [IslandEffect] {
        guard !isPaused, !isConcealed else { return [] }
        switch direction {
        case .down:
            if openness != .open {
                guard rules.swipes.contains(.toggleOpen) else { return [] }
                return [.haptic(.trigger)] + open(rules)
            }
            let pages = cardPages(rules)
            guard rules.swipes.contains(.cycleActivity), !pages.isEmpty else { return [] }
            // The clock comes before the first page
            let index = pages.firstIndex(of: openedPage) ?? -1
            return turn(to: pages[(index + 1) % pages.count]) ? [.haptic(.trigger)] : []

        case .up:
            if openness == .open {
                guard rules.swipes.contains(.toggleOpen) else { return [] }
                return [.haptic(.trigger), .cancelTimer(.close)] + close()
            }
            guard rules.swipes.contains(.dismissActivity) else { return [] }
            if overlay != nil {
                return [.haptic(.trigger)] + nextOverlay()
            }
            guard let shown = visibleActivity else { return [] }
            if isOverVideo { isRecalled = false } else { tucked.insert(shown) }
            attention = .none
            return [.haptic(.trigger), .cancelTimer(.calmDown)]

        case .left, .right:
            let hasMusic = activities.contains(.nowPlaying) || cardPage?.shows(.nowPlaying) == true
            // Over a video the closed island is a drawer even with a player, or nothing could bring it back
            guard hasMusic, !isOverVideo || openness == .open else { return slide(direction, rules: rules) }
            let skip: IslandEffect.Skip = direction == .left ? .next : .previous
            guard rules.swipes.contains(.skipMedia), rules.skips.contains(skip) else { return [] }
            return [.haptic(.trigger), .skipTrack(skip)]
        }
    }

    /// Without a player or over a video the closed island works like a drawer: left puts everything away, right brings it back.
    private mutating func slide(_ direction: SwipeDirection, rules: IslandRules) -> [IslandEffect] {
        guard openness != .open, rules.swipes.contains(.dismissActivity) else { return [] }
        guard direction == .left else {
            let areSessionsGone = !activities.contains(.agentSessions) && filled.contains(.agentSessions)
            let isPutAway = isHushed && !activities.isEmpty
            guard areSessionsGone || isPutAway || activities.contains(where: tucked.contains) else { return [] }
            tucked = []
            isRecalled = isOverVideo
            return [.haptic(.trigger)] + (areSessionsGone ? [.recallSessions] : [])
        }
        guard overlay != nil || visibleActivity != nil else { return [] }
        // What was put away only because of the video is back after it
        if isOverVideo { isRecalled = false } else { tucked.formUnion(activities) }
        attention = .none
        return [.haptic(.trigger), .cancelTimer(.calmDown)] + (overlay == nil ? [] : nextOverlay())
    }
}
