import Testing
@testable import LiveNotchCore

/// Goes through a script the way the stage does, only without waiting for anything.
private struct Performance {
    private struct Entry {
        var time: Double
        var order: Int
        var event: IslandEvent
    }

    private(set) var state = IslandState()
    private(set) var isSwitchOn: Bool?
    private(set) var uselessSwipes: [SwipeDirection] = []
    private(set) var strayTouches = 0
    private(set) var phases: [IslandPhase] = []
    private let script: DemoScript
    private var time = 0.0
    private var queue: [Entry] = []
    private var timers: [IslandTimer: Double] = [:]
    private var count = 0

    init(_ script: DemoScript) {
        self.script = script
        for action in script.opening { begin(action) }
        run(until: 0)
    }

    mutating func play() {
        phases = [state.phase]
        for step in script.steps {
            run(until: time + step.pause)
            begin(step.action)
        }
        run(until: time + script.rest)
    }

    private mutating func begin(_ action: DemoAction) {
        if case .turn(let isOn) = action { isSwitchOn = isOn }
        for cue in action.cues {
            queue.append(Entry(time: time + cue.delay, order: count, event: cue.event))
            count += 1
        }
    }

    private mutating func run(until end: Double) {
        while true {
            let next = queue.min { ($0.time, $0.order) < ($1.time, $1.order) }
            let timer = timers.min { $0.value < $1.value }
            guard let moment = [next?.time, timer?.value].compactMap(\.self).min(), moment <= end else { break }
            time = max(time, moment)
            if let next, next.time <= timer?.value ?? .infinity {
                queue.removeAll { $0.order == next.order }
                send(next.event)
            } else if let timer {
                timers[timer.key] = nil
                send(.timerFired(timer.key))
            }
        }
        time = end
    }

    private mutating func send(_ event: IslandEvent) {
        switch event {
        case .swiped(let direction):
            if !state.isPointerInside { strayTouches += 1 }
            if !state.responds(to: direction, rules: script.rules) { uselessSwipes.append(direction) }
        case .clicked:
            if !state.isPointerInside { strayTouches += 1 }
        default: break
        }
        for effect in state.handle(event, rules: script.rules) {
            switch effect {
            case .startTimer(let timer, let seconds): timers[timer] = time + seconds
            case .cancelTimer(let timer): timers[timer] = nil
            default: if let action = DemoAction(answering: effect) { begin(action) }
            }
        }
        if phases.last != state.phase { phases.append(state.phase) }
    }
}

@Suite("Demonstrations")
struct DemoTests {
    @Test("A demonstration can go round and round", arguments: Demo.allCases)
    func ends(where demo: Demo) {
        var once = Performance(demo.script)
        let (phase, activity, isSwitchOn) = (once.state.phase, once.state.visibleActivity, once.isSwitchOn)
        once.play()
        #expect(once.state.phase == phase)
        #expect(once.state.visibleActivity == activity)
        #expect(once.isSwitchOn == isSwitchOn)
        #expect(once.state.overlay == nil)
        #expect(once.state.openness == .closed)
        #expect(!once.state.isPointerInside)
    }

    @Test("Something happens, and not for too long", arguments: Demo.allCases)
    func shows(_ demo: Demo) {
        let script = demo.script
        var run = Performance(script)
        run.play()
        #expect(run.phases.count > 1 || script.toggle != nil)
        #expect((3...17).contains(script.duration), "\(script.duration) s")
        #expect(script.steps.allSatisfy { $0.pause >= 0 })
    }

    @Test("Every gesture is made over the island and does something", arguments: Demo.allCases)
    func means(_ demo: Demo) {
        var run = Performance(demo.script)
        run.play()
        #expect(run.uselessSwipes.isEmpty)
        #expect(run.strayTouches == 0)
    }

    @Test("A drawn switch is there exactly when something flips it", arguments: Demo.allCases)
    func flips(_ demo: Demo) {
        let script = demo.script
        let turns = script.steps.compactMap { if case .turn(let isOn) = $0.action { isOn } else { nil } }
        #expect((script.toggle != nil) == !turns.isEmpty)
        #expect((script.toggle != nil) == script.opening.contains { if case .turn = $0 { true } else { false } })
        #expect(zip(turns, turns.dropFirst()).allSatisfy { $0 != $1 })
    }

    @Test("Every switch belongs to a setting of its own")
    func switches() {
        for toggle in DemoToggle.allCases {
            var preferences = Preferences()
            preferences[keyPath: toggle.field].toggle()
            #expect(preferences != Preferences())
            #expect(Demo.allCases.contains { $0.script.toggle == toggle })
        }
        #expect(Set(DemoToggle.allCases.map(\.field)).count == DemoToggle.allCases.count)
    }

    @Test("The stage takes the looks of the person and nothing that is turned off")
    func stage() {
        var preferences = Preferences()
        preferences.motion.preset = .bouncy
        preferences.volume.style = .gradient
        preferences.calendar.showsTitles = false
        preferences.swipeToToggle = false
        preferences.hideFromScreenCapture = true
        let stage = preferences.onStage
        #expect(stage.motion == preferences.motion)
        #expect(stage.volume.style == .gradient)
        #expect(stage.calendar.showsTitles)
        #expect(stage.swipeToToggle)
        #expect(!stage.hideFromScreenCapture)
    }

    @Test("The sample sessions are what they are called")
    func sessions() throws {
        func session(_ sample: DemoSession) throws -> AgentSession { try #require(sample.sessions(at: 100).first) }
        #expect(try session(.works).isBusy)
        #expect(try session(.helpers).helperCount == 3)
        let step = try #require(try session(.plan).step)
        #expect(step == (2, 3))
        #expect(try session(.asks).activity == .asking)
        #expect(try session(.sleeps).activity == .asleep)
        #expect(try !session(.done).isBusy)
        #expect(try session(.fails).activity != session(.done).activity)
    }
}
