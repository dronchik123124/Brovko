import CoreGraphics
import Testing
@testable import LiveNotchCore

/// The windows below were seen on macOS 27.2.1, except for the ones that are said to be from an older system.
struct OverviewTests {
    private static let builtIn = CGRect(x: 0, y: 0, width: 1512, height: 982)
    private static let shield = WindowGlance(owner: "WindowManager", layer: 19, frame: builtIn)
    private static let bar = WindowGlance(owner: "WindowManager", layer: 14, frame: CGRect(x: 0, y: 0, width: 1512, height: 128))
    private static let tallBar = WindowGlance(owner: "WindowManager", layer: 14, frame: CGRect(x: 0, y: 0, width: 1512, height: 220))
    private static let thumbnail = WindowGlance(owner: "WindowManager", layer: 15, frame: CGRect(x: 330, y: 31, width: 169, height: 129))
    private static let usual = [
        WindowGlance(owner: "Finder", layer: 0, frame: CGRect(x: 100, y: 100, width: 900, height: 600)),
        WindowGlance(owner: "Safari", layer: 0, frame: builtIn),
        WindowGlance(owner: "Dock", layer: 20, frame: builtIn),
        WindowGlance(owner: "Window Server", layer: 24, frame: CGRect(x: 0, y: 0, width: 1512, height: 33)),
        WindowGlance(owner: "Live Notch", layer: 26, frame: CGRect(x: 446, y: -2, width: 620, height: 322)),
    ]

    private static func isOpen(_ windows: [WindowGlance], displays: [CGRect] = [builtIn]) -> Bool {
        Overview.isOpen(usual + windows, displays: displays)
    }

    @Test(arguments: [[bar, shield], [shield], [bar], [tallBar, thumbnail], [tallBar, thumbnail, shield]])
    func missionControlAndTheWindowsOfOneApp(windows: [WindowGlance]) {
        #expect(Self.isOpen(windows))
    }

    @Test func aUsualDesktopIsNotAnOverview() {
        #expect(!Self.isOpen([]))
        #expect(!Overview.isOpen([], displays: [Self.builtIn]))
        #expect(!Overview.isOpen([Self.shield], displays: []))
    }

    @Test func showDesktopLeavesTheIslandWhereItIs() {
        #expect(!Self.isOpen([WindowGlance(owner: "WindowManager", layer: 18, frame: Self.builtIn)]))
    }

    /// Reported for macOS 27: an icon of Stage Manager at the level of the shield while its strip is hidden.
    @Test func iconsOfStageManagerAreTooSmall() {
        let icon = WindowGlance(owner: "WindowManager", layer: 19, frame: CGRect(x: 0, y: 300, width: 66, height: 82))
        #expect(!Self.isOpen([icon, icon]))
        #expect(Self.isOpen([icon, Self.shield]))
        #expect(!Self.isOpen([WindowGlance(owner: "WindowManager", layer: 14, frame: icon.frame)]))
    }

    @Test func theBarReachesFromEdgeToEdge() {
        for x in [0.0, 812] {
            let part = WindowGlance(owner: "WindowManager", layer: 14, frame: CGRect(x: x, y: 0, width: 700, height: 128))
            #expect(!Self.isOpen([part]))
        }
    }

    @Test func olderSystemsDrawItInTheDock() {
        #expect(Self.isOpen([WindowGlance(owner: "Dock", layer: 18, frame: Self.builtIn)]))
        #expect(!Self.isOpen([WindowGlance(owner: "Dock", layer: 18, frame: CGRect(x: 600, y: 900, width: 80, height: 60))]))
    }

    @Test func anotherAppAtTheSameLevelDoesNotCount() {
        for layer in [14, 18, 19] {
            #expect(!Self.isOpen([WindowGlance(owner: "Somebody", layer: layer, frame: Self.builtIn)]))
        }
    }

    @Test func anyDisplayIsEnough() {
        let second = CGRect(x: 1512, y: -458, width: 2560, height: 1440)
        let shield = WindowGlance(owner: "WindowManager", layer: 19, frame: second)
        let bar = WindowGlance(owner: "WindowManager", layer: 14, frame: CGRect(x: 1512, y: -458, width: 2560, height: 150))
        #expect(Self.isOpen([shield], displays: [Self.builtIn, second]))
        #expect(Self.isOpen([bar], displays: [Self.builtIn, second]))
        // As wide as a display, but in the middle of nowhere
        #expect(!Self.isOpen([WindowGlance(owner: "WindowManager", layer: 14, frame: bar.frame.offsetBy(dx: 0, dy: 400))], displays: [Self.builtIn, second]))
    }

    @Test func aFractionOfAPointIsForgiven() {
        let scaled = WindowGlance(owner: "WindowManager", layer: 19, frame: CGRect(x: 0.4, y: 0.4, width: 1511.5, height: 981.5))
        #expect(Self.isOpen([scaled]))
    }
}
