import CoreGraphics
import Testing
@testable import LiveNotchCore

/// The windows are those of macOS 27.2.1 on a display with a camera.
struct VideoSpacesTests {
    private static let display = CGRect(x: 0, y: 0, width: 1512, height: 982)
    private static let player: Int32 = 500
    private static let space: UInt64 = 2188

    private var videos = VideoSpaces()

    private static func window(y: Double, height: Double, width: Double = 1512, layer: Int = 0, app: Int32 = player, alpha: Double = 1) -> WindowGlance {
        WindowGlance(owner: "Player", layer: layer, frame: CGRect(x: 0, y: y, width: width, height: height), app: app, alpha: alpha)
    }

    private static let page = window(y: 33, height: 949)
    private static let titleBar = window(y: 33, height: 32, alpha: 0)
    private static let chromeVideo = [window(y: -73, height: 41, alpha: 0), window(y: -79, height: 47), window(y: 33, height: 115), page]
    private static let chromeTabs = [
        window(y: 33, height: 41, alpha: 0), window(y: 74, height: 47, alpha: 0), window(y: 33, height: 124), window(y: 121, height: 861),
    ]
    private static let safariTabs = [window(y: 33, height: 66), page]

    @discardableResult
    private mutating func look(_ windows: [WindowGlance], awake: Set<Int32> = [player], topInset: Double = 32) -> Bool {
        videos.look(at: Self.space, on: Self.display, topInset: topInset, windows: windows, awake: awake)
        return videos.contains(Self.space)
    }

    @Test(arguments: [[titleBar, page], chromeVideo])
    mutating func aVideoFillsTheScreen(windows: [WindowGlance]) {
        #expect(look(windows))
        #expect(!videos.contains(Self.space + 1))
    }

    @Test(arguments: [safariTabs, chromeTabs])
    mutating func aVideoInAPageWithTabsDoesNot(windows: [WindowGlance]) {
        #expect(!look(windows))
    }

    /// The title bar comes out while the pointer is at the top edge.
    @Test mutating func aBareTitleBarIsNoToolbar() {
        #expect(look([Self.window(y: 33, height: 32), Self.page]))
    }

    @Test mutating func anAppThatLetsTheScreenSleepShowsNoVideo() {
        #expect(!look([Self.titleBar, Self.page], awake: []))
        // Something in the menu bar keeps the screen on
        #expect(!look([Self.titleBar, Self.page], awake: [733]))
    }

    @Test mutating func aPausedVideoIsStillThere() {
        look(Self.chromeVideo)
        #expect(look(Self.chromeVideo, awake: []))
        #expect(!look(Self.chromeTabs, awake: []))
        #expect(!look(Self.chromeVideo, awake: []))
    }

    @Test mutating func halfOfTheScreenIsNotEnough() {
        #expect(!look([Self.window(y: 33, height: 949, width: 750)]))
        #expect(!look([Self.window(y: 33, height: 700)]))
        #expect(!look([Self.window(y: 33, height: 949, layer: 25)]))
    }

    @Test mutating func worksWithoutACamera() {
        #expect(look([Self.window(y: 0, height: 982)], topInset: 0))
        #expect(!look([Self.window(y: 88, height: 894)], topInset: 0))
    }
}
