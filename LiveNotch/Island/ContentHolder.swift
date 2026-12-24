import AppKit
import LiveNotchCore
import CoreImage.CIFilterBuiltins
import SwiftUI

/// Holds one kind of content and fades it as a single layer, which is several times cheaper
/// than asking SwiftUI to blur every icon and line of text on its own.
final class ContentHolder: NSView {
    private static let blurPath = "filters.blur.inputRadius"

    private var shown = ContentLook.hidden
    private var isBlurred = false

    init(_ content: some View) {
        super.init(frame: .zero)
        wantsLayer = true
        layerUsesCoreImageFilters = true
        let host = FirstMouseHost(rootView: content)
        // The island of the introduction hangs from the top of a window, and the title bar there must not push the content down
        host.safeAreaRegions = []
        host.sizingOptions = []
        host.autoresizingMask = [.width, .height]
        addSubview(host)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    /// Called at the start of a move. The content is drawn now, while the shape is still slow,
    /// because drawing it later, at full speed, costs a visible frame.
    func place(at frame: CGRect) {
        isHidden = false
        guard frame != self.frame else { return }
        self.frame = frame
        apply(shown, isForced: true)
    }

    /// Called when everything stands still. Nothing invisible stays in the window.
    func settle() { isHidden = shown.opacity == 0 }

    /// A control that is still fading in should not take a click meant for the island.
    var takesClicks: Bool { !isHidden && shown.opacity > 0.6 }

    func apply(_ look: ContentLook, isForced: Bool = false) {
        guard look != shown || isForced, let layer else { return }
        shown = look
        alphaValue = look.opacity
        // The content grows out of the camera, so the middle of the top edge stays in place
        let middle = bounds.width / 2
        var transform = CATransform3DMakeTranslation(middle * (1 - look.scale), 0, 0)
        transform = CATransform3DScale(transform, look.scale, look.scale, 1)
        // AppKit resets `transform` whenever the frame changes, but leaves this one alone
        layer.sublayerTransform = transform

        let needsBlur = look.blur > 0.05
        if needsBlur != isBlurred {
            isBlurred = needsBlur
            let blur = CIFilter.gaussianBlur()
            blur.name = "blur"
            contentFilters = needsBlur ? [blur] : []
        }
        if needsBlur { layer.setValue(look.blur, forKeyPath: Self.blurPath) }
    }
}

/// Our panels are almost never the key window, and without this the first click would only be swallowed.
final class FirstMouseHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
