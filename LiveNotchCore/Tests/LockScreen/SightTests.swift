import Testing
@testable import LiveNotchCore

struct SightTests {
    @Test func theLockScreenIsSeenOnlyWhenNothingElseIsInTheWay() {
        var sight = Sight()
        #expect(sight.isClear)
        #expect(!sight.isOnLockScreen)
        sight.set(.locked, true)
        #expect(sight.isOnLockScreen)
        for obstacle in Sight.Obstacle.allCases where obstacle != .locked {
            sight.set(obstacle, true)
            #expect(!sight.isOnLockScreen)
            sight.set(obstacle, false)
            #expect(sight.isOnLockScreen)
        }
        #expect(!sight.isClear)
    }

    @Test func aScreenSaverWithoutALockIsNotTheLockScreen() {
        var sight = Sight()
        sight.set(.screenSaver, true)
        #expect(!sight.isOnLockScreen)
        #expect(!sight.isClear)
        // The usual way: the saver starts first and the lock comes later
        sight.set(.locked, true)
        #expect(!sight.isOnLockScreen)
        sight.set(.screenSaver, false)
        #expect(sight.isOnLockScreen)
    }

    @Test func thePasswordComesUpOverARunningScreenSaver() {
        var sight = Sight()
        sight.set(.screenSaver, true)
        sight.set(.locked, true)
        sight.askPassword(true)
        #expect(sight.isOnLockScreen)
        #expect(!sight.isClear)
        // Nobody typed anything, and the saver has the screen for itself again
        sight.askPassword(false)
        #expect(!sight.isOnLockScreen)
        sight.askPassword(true)
        sight.set(.darkDisplays, true)
        #expect(!sight.isOnLockScreen)
    }

    @Test func theLastPasswordSaysNothingAboutTheNextScreenSaver() {
        var sight = Sight()
        sight.set(.locked, true)
        sight.askPassword(true)
        sight.set(.screenSaver, true)
        #expect(!sight.isOnLockScreen)
        sight.askPassword(true)
        sight.unlock()
        #expect(sight == Sight())
    }

    @Test func unlockingAlsoEndsAForgottenScreenSaver() {
        var sight = Sight()
        sight.set(.locked, true)
        sight.set(.screenSaver, true)
        sight.unlock()
        #expect(sight.isClear)
    }

    @Test func unlockingDoesNotLightTheDisplays() {
        var sight = Sight()
        sight.set(.locked, true)
        sight.set(.darkDisplays, true)
        sight.unlock()
        #expect(sight.obstacles == [.darkDisplays])
    }

    @Test func wakingUpGoesBackToTheLockScreen() {
        var sight = Sight()
        for obstacle in [Sight.Obstacle.locked, .darkDisplays, .sleep] { sight.set(obstacle, true) }
        sight.set(.sleep, false)
        #expect(!sight.isOnLockScreen)
        sight.set(.darkDisplays, false)
        #expect(sight.isOnLockScreen)
    }
}
