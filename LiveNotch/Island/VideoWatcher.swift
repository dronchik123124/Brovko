import AppKit
import IOKit.pwr_mgt
import LiveNotchCore

/// Tells when a display shows a fullscreen video. macOS does not announce it, and a browser can go from its own
/// fullscreen into that of a video without a change of Space. So this looks once a second, but only while
/// something is in fullscreen.
@MainActor
final class VideoWatcher {
    private static let pause = Duration.seconds(1)

    private let spaces: SpaceProbe
    private let changed: @MainActor () -> Void
    private var videos = VideoSpaces()
    private var watch: Task<Void, Never>?

    init(spaces: SpaceProbe, changed: @escaping @MainActor () -> Void) {
        self.spaces = spaces
        self.changed = changed
    }

    func isVideo(on display: CGDirectDisplayID) -> Bool { videos.contains(spaces.current(on: display)) }

    /// Has to be called again after every change of Space.
    func follow(_ displays: [CGDirectDisplayID]) {
        watch?.cancel()
        guard displays.contains(where: { spaces.isFullscreen(spaces.current(on: $0)) }) else { return }
        watch = Task { [weak self] in
            while !Task.isCancelled {
                await self?.look(at: displays)
                try? await Task.sleep(for: Self.pause, tolerance: Self.pause / 4)
            }
        }
    }

    func stop() { watch?.cancel() }

    private func look(at displays: [CGDirectDisplayID]) async {
        // Away from the main thread, because the window server may be slow to answer just when the island moves
        let (windows, awake) = await Task.detached(priority: .userInitiated) {
            (WindowGlance.onScreen(), Self.appsThatKeepScreenOn())
        }.value
        guard !Task.isCancelled else { return }
        let old = videos
        for display in displays {
            let space = spaces.current(on: display)
            guard spaces.isFullscreen(space) else { continue }
            let inset = NSScreen.screens.first { $0.displayID == display }?.safeAreaInsets.top ?? 0
            videos.look(at: space, on: CGDisplayBounds(display), topInset: inset, windows: windows, awake: awake)
        }
        if videos != old { changed() }
    }

    nonisolated private static func appsThatKeepScreenOn() -> Set<Int32> {
        var answer: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&answer) == kIOReturnSuccess,
              let all = answer?.takeRetainedValue() as? [Int32: [[String: Any]]] else { return [] }
        // Two names of the same wish. Safari uses the first one, Chrome the second
        let wishes = [kIOPMAssertPreventUserIdleDisplaySleep, kIOPMAssertionTypeNoDisplaySleep]
        return Set(all.filter { _, assertions in
            assertions.contains { assertion in
                (assertion[kIOPMAssertionTypeKey] as? String).map(wishes.contains) == true
                    && assertion[kIOPMAssertionLevelKey] as? Int != Int(kIOPMAssertionLevelOff)
            }
        }.keys)
    }
}
