extension IslandState {
    mutating func handleActivity(_ event: IslandEvent, rules: IslandRules) -> [IslandEffect] {
        switch event {
        case .activityStarted(let kind):
            tucked.remove(kind)
            guard !activities.contains(kind) else { return [] }
            activities.insert(kind, at: 0)
            ended.removeAll { $0 == kind }
            // The next turn of a chat that is still in the card is nothing new, what the person has turned to stays
            if kind != .agentSessions || !filled.contains(kind) { chosen = nil }
            return []

        case .activityChanged(let kind):
            tucked.remove(kind)
            return []

        case .activityEnded(let kind):
            if activities.contains(kind) { ended.insert(kind, at: 0) }
            activities.removeAll { $0 == kind }
            tucked.remove(kind)
            if chosen == kind { chosen = nil }
            leaveEmptyPage(rules)
            if kind == .agentSessions, previewsAgents { return [] }
            let effects = endPeek(of: kind)
            guard kind == .agentSessions, attention != .none else { return effects }
            attention = .none
            return effects + [.cancelTimer(.calmDown)]

        case .contentChanged(let kind, let isThere):
            if isThere { filled.insert(kind) } else { filled.remove(kind) }
            leaveEmptyPage(rules)
            return []

        case .agentRows(let count):
            agentRows = min(3, max(1, count))
            return []

        case .agentPreview(let display):
            let wasPreviewCard = agentPreview == .card && isPreview
            agentPreview = display
            if display == .card, !isPaused, !isConcealed {
                isPreview = true
                return open(rules) + [.cancelTimer(.close), .cancelTimer(.endPreview)]
            }
            let effects = wasPreviewCard ? close() : []
            guard display == nil else { return effects }
            leaveEmptyPage(rules)
            return effects + endPeek(of: .agentSessions) + handleActivity(.attentionResolved, rules: rules)

        case .attentionRequested:
            guard previewsAgents || activities.contains(.agentSessions) else { return [] }
            if !previewsAgents { tucked.remove(.agentSessions) }
            attention = .calling
            return [.startTimer(.calmDown, rules.attentionPulse)] + pulse(rules)

        case .attentionResolved:
            guard attention != .none else { return [] }
            attention = .none
            return [.cancelTimer(.calmDown)]

        default:
            return []
        }
    }

    /// The clock always has something to show, so a new activity does not push it away.
    private mutating func leaveEmptyPage(_ rules: IslandRules) {
        guard openness == .open, openedPage != .clock else { return }
        let pages = cardPages(rules)
        if !pages.contains(openedPage) { openedPage = pages.first ?? .clock }
    }

    /// An open card and a hidden island stay as they are.
    func pulse(_ rules: IslandRules) -> [IslandEffect] {
        guard attention == .calling else { return [] }
        let isSeen = openness != .open && !isPaused && !isConcealed
        return (isSeen ? [.pulse] : []) + [.startTimer(.pulse, rules.pulsePause)]
    }
}
