import Testing
@testable import LiveNotchCore

/// A result is for somebody, so it waits for them. The suite plays the app: it says when the Mac was touched last
/// and hears the pointer, but never the keys, only while somebody asks for it.
struct AgentPresenceTests {
    var sessions = AgentSessions()
    var now = 1000.0
    var touch = 1000.0

    @discardableResult
    mutating func check() -> [AgentSessions.Event] {
        sessions.lastTouch = touch
        return sessions.check(at: now)
    }

    @discardableResult
    mutating func wait(_ seconds: Double) -> [AgentSessions.Event] {
        let end = now + seconds
        var events: [AgentSessions.Event] = []
        while let next = sessions.nextCheck, next <= end {
            #expect(next >= now, "a moment that has passed would make the app ask without end")
            now = max(now, next)
            events += check()
        }
        now = end
        return events
    }

    @discardableResult
    mutating func send(_ event: HookEvent, _ session: String = "a", after seconds: Double = 2) -> [AgentSessions.Event] {
        let early = wait(seconds)
        var message = AgentMessage(event, session: session, time: now)
        message.process = Int32(session.utf8.first!)
        sessions.lastTouch = touch
        return early + sessions.receive(message, at: now)
    }

    @discardableResult
    mutating func movePointer() -> [AgentSessions.Event] {
        touch = now
        return sessions.awaitsTouch ? check() : []
    }

    mutating func cover(_ isCovered: Bool) -> [AgentSessions.Event] {
        sessions.isInSight = !isCovered
        return check()
    }

    var lead: AgentSession? { sessions.sessions.first }
    var working: Double { AgentSessions.absence * 3 }

    @Test mutating func whatWasCalledBackStaysAsLongAsInTheCard() {
        sessions.stay = 5 * 60
        send(.userPromptSubmit)
        send(.stop)
        movePointer()
        let end = now
        wait(sessions.farewell)
        #expect(!sessions.isShown)
        movePointer()
        #expect(sessions.recall(at: now) == [.appeared])
        #expect(sessions.recall(at: now) == [])
        #expect(wait(60) == [])
        #expect(lead?.activity == .asleep)
        #expect(wait(end + sessions.stay - now) == [.vanished])
        #expect(sessions.sessions.isEmpty)
    }

    @Test mutating func afterTheNextTurnItHidesByItselfAgain() {
        send(.userPromptSubmit)
        send(.stop)
        movePointer()
        wait(sessions.farewell)
        movePointer()
        _ = sessions.recall(at: now)
        movePointer()
        send(.userPromptSubmit)
        send(.stop)
        movePointer()
        #expect(wait(sessions.farewell) == [.vanished])
    }

    @Test mutating func aResultWaitsForSomebodyWhoIsAway() {
        send(.userPromptSubmit)
        send(.stop, after: working)
        let end = now
        #expect(wait(5 * 3600) == [])
        #expect(sessions.isShown)
        #expect(lead?.activity == .done)
        #expect(movePointer() == lead.map { [.finished($0)] })
        #expect(lead?.clockStart == end)
        #expect(wait(sessions.farewell - 1) == [])
        #expect(wait(1) == [.vanished])
        // The time in the card begins with the return too
        wait(sessions.stay - sessions.farewell - 1)
        #expect(sessions.sessions.count == 1)
        wait(1)
        #expect(sessions.sessions.isEmpty)
    }

    @Test mutating func aResultThatCameRightAfterLeavingIsToldOnReturn() {
        send(.userPromptSubmit)
        send(.stop, after: 20)
        let end = now
        #expect(wait(sessions.farewell) == [.vanished])
        #expect(wait(3600) == [])
        let events = movePointer()
        #expect(events.first == .appeared)
        #expect(events.count == 2)
        #expect(lead?.activity == .done)
        #expect(lead?.clockStart == end)
        #expect(wait(sessions.farewell) == [.vanished])
    }

    @Test mutating func whoHasStayedIsNotToldTwice() {
        send(.userPromptSubmit)
        send(.stop, after: 20)
        #expect(sessions.awaitsTouch)
        wait(3)
        #expect(movePointer() == [])
        #expect(!sessions.awaitsTouch)
        #expect(wait(sessions.farewell - 3) == [.vanished])
        // Reads the answer for a while
        wait(200)
        #expect(movePointer() == [])
        #expect(check() == [])
        #expect(!sessions.isShown)
    }

    @Test(arguments: [3.0, 40, 90])
    mutating func keysCountAlthoughNobodyHearsThem(moment: Double) {
        send(.userPromptSubmit)
        send(.stop, after: 20)
        var events = wait(moment)
        touch = now
        events += wait(1000)
        #expect(events == [.vanished])
        #expect(!sessions.awaitsTouch)
        #expect(movePointer() == [])
        #expect(!sessions.isShown)
    }

    @Test mutating func aCoveredIslandKeepsTheResult() {
        send(.userPromptSubmit)
        #expect(cover(true) == [])
        send(.stop, after: 20)
        // At work in a full screen app
        for _ in 0..<30 {
            #expect(wait(60) == [])
            #expect(movePointer() == [])
        }
        #expect(cover(false) == lead.map { [.finished($0)] })
        #expect(wait(sessions.farewell) == [.vanished])
        #expect(cover(true) == [])
        #expect(cover(false) == [])
    }

    @Test mutating func whatWasSeenBeforeTheIslandWasCoveredIsOldNews() {
        send(.userPromptSubmit)
        send(.stop, after: 20)
        wait(1)
        movePointer()
        #expect(cover(true) == [])
        #expect(wait(sessions.farewell) == [.vanished])
        touch = now
        #expect(cover(false) == [])
    }

    @Test mutating func anErrorWaitsToo() {
        send(.userPromptSubmit)
        send(.stopFailure, after: working)
        #expect(wait(5 * 3600) == [])
        #expect(movePointer() == lead.map { [.failed($0)] })
        #expect(lead?.activity == .failed)
        #expect(wait(AgentSessions.errorLife - 1) == [])
        #expect(wait(1) == [.vanished])
    }

    @Test mutating func aResultIsToldEvenIfAnotherSessionStillWorks() {
        send(.userPromptSubmit, "a")
        send(.userPromptSubmit, "b", after: working)
        send(.stop, "a")
        wait(300)
        let events = movePointer()
        #expect(lead?.id == "b")
        #expect(events == sessions.sessions.last.map { [.finished($0)] })
        #expect(wait(sessions.farewell) == [])
        #expect(sessions.sessions.map(\.isCardOnly) == [false, true])
    }

    @Test mutating func ofSeveralResultsTheMostImportantIsTold() {
        for session in ["a", "b", "c"] { send(.userPromptSubmit, session) }
        send(.stop, "a", after: working)
        send(.stopFailure, "b")
        send(.stop, "c")
        wait(300)
        let events = movePointer()
        #expect(events.count == 1)
        guard case .failed(let session) = events.first else { return #expect(Bool(false)) }
        #expect(session.id == "b")
    }

    @Test mutating func whoComesBackWithANewPromptIsNotToldAboutTheOldOne() {
        send(.userPromptSubmit)
        send(.stop, after: working)
        wait(3600)
        touch = now + 1
        #expect(send(.userPromptSubmit) == [.started])
        #expect(!sessions.awaitsTouch)
    }

    @Test mutating func nothingStaysLitOnceEverythingIsDoneAndSeen() {
        var random = SeededRandom(seed: 12)
        for _ in 0..<200 {
            sessions = AgentSessions()
            sessions.idleDuration = .random(in: AgentSettings.idleRange, using: &random)
            touch = now
            var isShown = false
            func note(_ events: [AgentSessions.Event]) {
                for event in events {
                    if event == .appeared { #expect(!isShown); isShown = true }
                    if event == .vanished { #expect(isShown); isShown = false }
                }
                #expect(isShown == sessions.isShown)
            }
            for _ in 0..<40 {
                let session = ["a", "b", "c"].randomElement(using: &random)!
                let event = [HookEvent.userPromptSubmit, .stop, .stopFailure, .sessionStart, .interrupt, .sessionEnd].randomElement(using: &random)!
                note(send(event, session, after: .random(in: 0...200, using: &random)))
                switch Int.random(in: 0..<6, using: &random) {
                case 0, 1: note(movePointer())
                case 2: touch = now
                case 3: note(cover(.random(using: &random)))
                default: break
                }
            }
            for session in ["a", "b", "c"] { note(send(.stop, session)) }
            note(cover(false))
            note(movePointer())
            note(wait(1))
            note(movePointer())
            note(wait(sessions.farewell))
            #expect(!sessions.isShown)
            #expect(!sessions.awaitsTouch)
            note(wait(sessions.stay))
            #expect(sessions.sessions.isEmpty)
            #expect(sessions.nextCheck == nil)
        }
    }
}
