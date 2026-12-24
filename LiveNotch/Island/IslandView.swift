import AppKit
import LiveNotchCore
import SwiftUI

/// Draws the island: a black shape with a shadow and a thin line, and the content clipped by the same shape.
final class IslandView: NSView {
    var clicked: (() -> Void)?
    var pointerCameClose: (() -> Void)?

    let compact: ContentHolder
    let overlay: ContentHolder
    let card: ContentHolder
    let row: ContentHolder
    let line: ContentHolder

    private let shape = CAShapeLayer()
    private let outline = CAShapeLayer()
    private let clip = CAShapeLayer()
    private let contents = FlippedView()

    private var contour: IslandContour?
    private var wakeArea: NSTrackingArea?

    init(compact: some View, overlay: some View, card: some View, row: some View, line: some View) {
        self.compact = ContentHolder(compact)
        self.overlay = ContentHolder(overlay)
        self.card = ContentHolder(card)
        self.row = ContentHolder(row)
        self.line = ContentHolder(line)
        super.init(frame: CGRect(origin: .zero, size: IslandLayout.canvas))
        wantsLayer = true

        shape.fillColor = .black
        shape.shadowColor = .black
        shape.shadowRadius = 14
        shape.shadowOffset = CGSize(width: 0, height: 6)
        outline.fillColor = nil
        outline.strokeColor = CGColor(gray: 1, alpha: 0.16)
        outline.lineWidth = 1

        contents.frame = bounds
        contents.wantsLayer = true
        for holder in [self.compact, self.overlay, self.card, self.row, self.line] { contents.addSubview(holder) }
        layer?.addSublayer(shape)
        addSubview(contents)
        layer?.addSublayer(outline)
        contents.layer?.mask = clip
        for layer in [shape, outline, clip] { layer.position = CGPoint(x: bounds.midX, y: 0) }
    }

    convenience init(
        content: IslandContent, music: MusicModel, agents: AgentModel, calendar: CalendarModel, notices: NoticeModel, localizer: Localizer
    ) {
        self.init(
            compact: CompactContent().environment(content).environment(music).environment(agents).environment(calendar).environment(notices)
                .localized(by: localizer),
            overlay: OverlayContent().environment(content).environment(notices).localized(by: localizer),
            card: CardContent().environment(content).environment(music).environment(agents).environment(calendar).localized(by: localizer),
            row: RowContent().environment(content).environment(notices).localized(by: localizer),
            line: LineContent().environment(content).environment(music).environment(agents).localized(by: localizer)
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    /// Puts the content of a layout where it belongs, before the shape begins to move there.
    func place(_ layout: IslandLayout) {
        func onScreen(_ rect: CGRect) -> CGRect { rect.offsetBy(dx: bounds.midX, dy: 0) }
        switch layout.content {
        case .none: break
        case .compact: compact.place(at: onScreen(layout.contentFrame))
        case .overlay: overlay.place(at: onScreen(layout.contentFrame))
        case .card: card.place(at: onScreen(layout.pagesFrame))
        }
        if let row = layout.row { self.row.place(at: onScreen(row)) }
        if let line = layout.line { self.line.place(at: onScreen(line)) }
    }

    func draw(_ frame: IslandFrame, hasOutline: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if frame.contour != contour {
            contour = frame.contour
            let path = frame.contour.path()
            shape.path = path
            shape.shadowPath = path
            clip.path = path
            outline.path = frame.contour.edge()
        }
        shape.shadowOpacity = Float(0.42 * frame.lift)
        outline.opacity = hasOutline ? Float(frame.lift) : 0
        compact.apply(frame.compact)
        overlay.apply(frame.overlay)
        card.apply(frame.card)
        row.apply(frame.row)
        line.apply(frame.line)
        CATransaction.commit()
    }

    func settle() {
        for holder in [compact, overlay, card, row, line] { holder.settle() }
    }

    /// The part of the screen where the pointer wakes the island up. Outside it mouse moves cost nothing.
    func watchForPointer(in rect: CGRect) {
        let rect = rect.offsetBy(dx: bounds.midX, dy: 0).intersection(bounds)
        guard rect != wakeArea?.rect else { return }
        if let wakeArea { removeTrackingArea(wakeArea) }
        let area = NSTrackingArea(rect: rect, options: [.mouseEnteredAndExited, .activeAlways], owner: self)
        addTrackingArea(area)
        wakeArea = area
    }

    override func mouseEntered(with event: NSEvent) { pointerCameClose?() }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard let contour, contour.contains(CGPoint(x: local.x - bounds.midX, y: local.y)) else { return nil }
        return card.takesClicks ? super.hitTest(point) : self
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { clicked?() }
}

/// Counts from the top like the contour does. A layer inherits this from its view.
private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
