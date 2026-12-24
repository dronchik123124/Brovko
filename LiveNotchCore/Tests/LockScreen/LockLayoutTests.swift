import CoreGraphics
import Testing
@testable import LiveNotchCore

struct LockLayoutTests {
    @Test(arguments: [
        CGRect(x: 0, y: 0, width: 1512, height: 982),
        CGRect(x: 0, y: 0, width: 1024, height: 665),
        CGRect(x: 0, y: 0, width: 3840, height: 2160),
        CGRect(x: -1920, y: 300, width: 1920, height: 1080),
    ])
    func keepsAwayFromTheClockAndThePassword(screen: CGRect) {
        let frame = LockLayout.frame(on: screen)
        #expect(screen.contains(frame))
        #expect(abs(frame.midX - screen.midX) <= 0.5)
        #expect(frame.minY >= screen.minY + screen.height * LockLayout.password)
        #expect(frame.maxY <= screen.maxY - screen.height * LockLayout.clock)
        #expect(frame.origin.x == frame.origin.x.rounded() && frame.origin.y == frame.origin.y.rounded())
    }
}
