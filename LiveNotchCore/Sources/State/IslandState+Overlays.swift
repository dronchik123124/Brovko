extension IslandState {
    mutating func show(_ new: Overlay, seconds: Double) -> [IslandEffect] {
        guard !isPaused else { return [] }
        if case .hud(let hud) = new {
            if let overlay, !overlay.isHUD { wait(with: overlay, seconds: overlaySeconds) }
            return start(new, seconds: seconds) + (hud.limit.map { [.push($0)] } ?? [])
        }
        guard !isConcealed || keepsNews else { return [] }
        if new.isPeek, openness == .open { return [] }
        if isHushed, new == .peek(.nowPlaying) { return [] }
        // A person who is being waited for matters more than the next song
        if new.isPeek, new != .peek(.agentSessions), attention != .none { return [] }
        let isBusy = overlay.map { $0.isHUD || (new.isAlert && isCall($0)) } ?? false
        if isConcealed || isBusy {
            wait(with: new, seconds: seconds)
            return []
        }
        if let overlay, overlay.isAlert, new.isPeek {
            guard isCall(new) else { return [] }
            wait(with: overlay, seconds: overlaySeconds)
        }
        return start(new, seconds: seconds)
    }

    mutating func wait(with overlay: Overlay, seconds: Double) {
        let waiting = Waiting(overlay: overlay, seconds: seconds)
        if overlay.isAlert { waitingAlert = waiting } else { waitingPeek = waiting }
    }

    /// A session that waits for an answer goes before the battery and the headphones.
    private func isCall(_ overlay: Overlay) -> Bool { overlay == .peek(.agentSessions) && attention != .none }

    mutating func start(_ new: Overlay, seconds: Double) -> [IslandEffect] {
        overlay = new
        overlaySeconds = seconds
        return [.startTimer(.overlay, seconds)]
    }

    /// Without the activity there is nothing to tell about.
    mutating func endPeek(of kind: ActivityKind) -> [IslandEffect] {
        if waitingPeek?.overlay == .peek(kind) { waitingPeek = nil }
        return overlay == .peek(kind) ? nextOverlay() : []
    }

    mutating func nextOverlay() -> [IslandEffect] {
        overlay = nil
        guard !isConcealed else { return [.cancelTimer(.overlay)] }
        let peek = waitingPeek
        waitingPeek = nil
        // Other news are only worth it when nobody is waited for and nothing more important waits
        if let peek, openness != .open, isCall(peek.overlay) || (attention == .none && waitingAlert == nil) {
            return start(peek.overlay, seconds: peek.seconds)
        }
        guard let alert = waitingAlert else { return [.cancelTimer(.overlay)] }
        waitingAlert = nil
        return start(alert.overlay, seconds: alert.seconds)
    }
}

extension Overlay {
    var isHUD: Bool { if case .hud = self { true } else { false } }
    var isAlert: Bool { if case .alert = self { true } else { false } }
    var isPeek: Bool { if case .peek = self { true } else { false } }
}
