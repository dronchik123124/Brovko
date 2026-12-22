extension IslandState {
    mutating func show(_ new: Overlay, seconds: Double) -> [IslandEffect] {
        guard !isPaused else { return [] }
        if case .hud(let hud) = new {
            if let overlay, !overlay.isHUD {
                waitingOverlay = Waiting(overlay: overlay, seconds: overlaySeconds)
            }
            return start(new, seconds: seconds) + (hud.limit.map { [.push($0)] } ?? [])
        }
        guard !isConcealed else { return [] }
        if new == .peek, openness == .open { return [] }
        if let overlay, overlay.isHUD {
            if new != .peek || waitingOverlay == nil { waitingOverlay = Waiting(overlay: new, seconds: seconds) }
            return []
        }
        if new == .peek, overlay?.isAlert == true { return [] }
        return start(new, seconds: seconds)
    }

    mutating func start(_ new: Overlay, seconds: Double) -> [IslandEffect] {
        overlay = new
        overlaySeconds = seconds
        return [.startTimer(.overlay, seconds)]
    }

    mutating func nextOverlay() -> [IslandEffect] {
        overlay = nil
        guard let next = waitingOverlay else { return [.cancelTimer(.overlay)] }
        waitingOverlay = nil
        if next.overlay == .peek, openness == .open { return [.cancelTimer(.overlay)] }
        return start(next.overlay, seconds: next.seconds)
    }
}

extension Overlay {
    var isHUD: Bool { if case .hud = self { true } else { false } }
    var isAlert: Bool { if case .alert = self { true } else { false } }
}
