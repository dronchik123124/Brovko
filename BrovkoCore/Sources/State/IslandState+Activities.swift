extension IslandState {
    mutating func handleActivity(_ event: IslandEvent, rules: IslandRules) -> [IslandEffect] {
        switch event {
        case .activityStarted(let kind):
            tucked.remove(kind)
            guard !activities.contains(kind) else { return [] }
            activities.insert(kind, at: 0)
            chosen = nil
            return []

        case .activityChanged(let kind):
            tucked.remove(kind)
            return []

        case .activityEnded(let kind):
            activities.removeAll { $0 == kind }
            tucked.remove(kind)
            if chosen == kind { chosen = nil }
            if openedActivity == kind { openedActivity = activities.first }
            guard kind == .agentSessions, attention != .none else { return [] }
            attention = .none
            return [.cancelTimer(.calmDown)]

        case .attentionRequested:
            guard activities.contains(.agentSessions) else { return [] }
            tucked.remove(.agentSessions)
            attention = .calling
            return [.startTimer(.calmDown, rules.attentionPulse)]

        case .attentionResolved:
            guard attention != .none else { return [] }
            attention = .none
            return [.cancelTimer(.calmDown)]

        default:
            return []
        }
    }
}
