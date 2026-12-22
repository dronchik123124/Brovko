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
                    return effects + open()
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
            return open()

        case .clickedOutside, .escapePressed:
            guard openness == .open else { return [] }
            return close()

        default:
            return []
        }
    }

    mutating func open() -> [IslandEffect] {
        openedActivity = visibleActivity ?? activities.first
        openness = .open
        canReopen = false
        if overlay == .peek { overlay = nil }
        return [.cancelTimer(.openOnHover), .cancelTimer(.reopen)] + (overlay == nil ? [.cancelTimer(.overlay)] : [])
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
        openedActivity = nil
        return effects
    }

    mutating func swipe(_ direction: SwipeDirection, rules: IslandRules) -> [IslandEffect] {
        guard !isPaused, !isConcealed else { return [] }
        switch direction {
        case .down:
            if openness != .open {
                guard rules.swipes.contains(.toggleOpen) else { return [] }
                return [.haptic(.trigger)] + open()
            }
            guard rules.swipes.contains(.cycleActivity), !activities.isEmpty else { return [] }
            // The idle page comes before the first activity
            let index = openedActivity.flatMap { activities.firstIndex(of: $0) } ?? -1
            let next = activities[(index + 1) % activities.count]
            guard next != openedActivity else { return [] }
            openedActivity = next
            chosen = next
            tucked.remove(next)
            return [.haptic(.trigger)]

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
            tucked.insert(shown)
            attention = .none
            return [.haptic(.trigger), .cancelTimer(.calmDown)]

        case .left, .right:
            guard rules.swipes.contains(.skipMedia), activities.contains(.nowPlaying) else { return [] }
            return [.haptic(.trigger), .skipTrack(direction == .left ? .next : .previous)]
        }
    }
}
