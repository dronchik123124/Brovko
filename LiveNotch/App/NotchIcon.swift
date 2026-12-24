import AppKit

/// The app icon in one color: a screen, the notch at its top and two eyes. It takes the color of the place where it stands.
enum NotchIcon {
    static func image() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.set()
            let screen = NSBezierPath(roundedRect: NSRect(x: 1.75, y: 1.75, width: 14.5, height: 14.5), xRadius: 4, yRadius: 4)
            screen.lineWidth = 1.5
            screen.stroke()

            let notch = NSBezierPath()
            notch.windingRule = .evenOdd
            notch.move(to: NSPoint(x: 4, y: 1.75))
            notch.line(to: NSPoint(x: 14, y: 1.75))
            notch.appendArc(from: NSPoint(x: 14, y: 10.5), to: NSPoint(x: 9, y: 10.5), radius: 3.5)
            notch.appendArc(from: NSPoint(x: 4, y: 10.5), to: NSPoint(x: 4, y: 1.75), radius: 3.5)
            notch.close()
            for x in [6.5, 10.0] {
                notch.appendRoundedRect(NSRect(x: x, y: 4, width: 1.5, height: 3.5), xRadius: 0.75, yRadius: 0.75)
            }
            notch.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Live Notch"
        return image
    }
}
