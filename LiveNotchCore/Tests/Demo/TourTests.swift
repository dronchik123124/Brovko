import Testing
@testable import LiveNotchCore

@Suite("The introduction")
struct TourTests {
    @Test("A show leaves nothing behind", arguments: Tour.allCases)
    func ends(where tour: Tour) {
        var run = Performance(tour.script)
        run.play()
        #expect(run.phases.count > 1)
        #expect(run.state == IslandState() || run.state.phase == .hidden)
        #expect(run.state.activities.isEmpty)
        #expect(run.state.overlay == nil)
        #expect(!run.state.isPointerInside)
        #expect(run.strayTouches == 0)
        #expect((3...8).contains(tour.script.duration), "\(tour.script.duration) s")
    }

    @Test("A gesture works after its preparation, whatever was before", arguments: Lesson.allCases, Lesson.allCases)
    func prepares(_ lesson: Lesson, after other: Lesson) {
        let rules = IslandRules()
        var state = IslandState()
        func get(_ state: inout IslandState, ready lesson: Lesson) {
            for action in lesson.preparation(for: state) {
                for cue in action.cues { _ = state.handle(cue.event, rules: rules) }
            }
        }
        get(&state, ready: other)
        _ = state.handle(.swiped(other.swipe), rules: rules)
        get(&state, ready: lesson)
        #expect(lesson.preparation(for: state).isEmpty)
        #expect(state.responds(to: lesson.swipe, rules: rules))

        let effects = state.handle(.swiped(lesson.swipe), rules: rules)
        switch lesson {
        case .open: #expect(state.openness == .open)
        case .close: #expect(state.openness == .closed)
        case .skip: #expect(effects.contains(.skipTrack(.next)))
        case .tuckAway: #expect(state.visibleActivity == nil)
        case .bringBack: #expect(state.visibleActivity == .calendar)
        }
    }

    @Test("Only the right way counts, and for the tracks both of them")
    func learns() {
        #expect(Lesson.allCases.allSatisfy { $0.isLearned(by: $0.swipe) })
        #expect(Lesson.allCases.filter { $0.isLearned(by: $0.swipe.opposite) } == [.skip])
        #expect(!Lesson.open.isLearned(by: .left))
    }
}
