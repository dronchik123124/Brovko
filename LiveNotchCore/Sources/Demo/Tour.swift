/// The short shows of the introduction. Each of them leaves the island as empty as it was, so they can go one after another.
public enum Tour: String, CaseIterable, Sendable {
    case music, volume, battery, devices, focus, calendar, sessions

    public var script: DemoScript {
        switch self {
        case .music:
            DemoScript(rest: 1.2, [
                (0.4, .music(.play)), (1.3, .pointer(.notch)), (0.6, .click), (0.2, .pointer(.card)),
                (2.3, .pointer(.away)), (0.9, .music(.stop)),
            ])
        case .volume:
            DemoScript(rest: 2.4, [0.44, 0.5, 0.56, 0.62, 0.68].enumerated().map { number, level in
                (number == 0 ? 0.4 : 0.22, .press(HUD(kind: .volume, level: level)))
            })
        case .battery: DemoScript(rest: 3.8, [(0.4, .battery(.pluggedIn, level: 64))])
        case .devices: DemoScript(rest: 4.2, [(0.4, .device(.airPodsPro, .connected))])
        case .focus: DemoScript(rest: 3.8, [(0.4, .focus(.work, isOn: true))])
        case .calendar:
            DemoScript(rest: 1, [
                (0.4, .event(.soon, seconds: 2.4)), (3.6, .island(.activityEnded(.calendar))), (0, .island(.contentChanged(.calendar, isThere: false))),
            ])
        case .sessions: DemoScript(rest: 0.8, [(0.4, .session(.works)), (1.3, .session(.asks)), (2.4, .session(.done)), (2.2, .session(.ends))])
        }
    }
}

/// One gesture to try in the introduction.
public enum Lesson: String, CaseIterable, Sendable {
    case open
    case close
    case skip
    case tuckAway
    case bringBack

    /// The way the fingers go.
    public var swipe: SwipeDirection {
        switch self {
        case .open: .down
        case .close, .tuckAway: .up
        case .skip: .left
        case .bringBack: .right
        }
    }

    /// Both ways along the tracks are right.
    public func isLearned(by direction: SwipeDirection) -> Bool {
        direction == swipe || (self == .skip && direction == swipe.opposite)
    }

    /// What has to happen on the island before the gesture makes sense. Nothing when it is ready.
    public func preparation(for state: IslandState) -> [DemoAction] {
        let isOpen = state.openness == .open
        var actions: [DemoAction] = []
        switch self {
        case .open, .close, .skip:
            if state.activities.contains(.calendar) { actions.append(.island(.activityEnded(.calendar))) }
            if !state.activities.contains(.nowPlaying) { actions.append(.music(.play)) }
            if self == .close, !isOpen { actions.append(.island(.clicked)) }
            if self != .close, isOpen { actions.append(.island(.clickedOutside)) }
        case .tuckAway, .bringBack:
            if isOpen { actions.append(.island(.clickedOutside)) }
            if state.activities.contains(.nowPlaying) { actions.append(.music(.stop)) }
            let isThere = state.activities.contains(.calendar)
            if !isThere { actions.append(.island(.activityStarted(.calendar))) }
            let isAway = isThere && state.visibleActivity != .calendar
            if self == .tuckAway, isAway { actions.append(.island(.swiped(.right))) }
            if self == .bringBack, !isAway { actions.append(.island(.swiped(.up))) }
        }
        return actions
    }
}
