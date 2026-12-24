import LiveNotchCore
import SwiftUI

/// Draws a contour with the middle of its top edge in the middle of the view.
struct IslandShape: Shape {
    var contour: IslandContour

    func path(in rect: CGRect) -> Path {
        Path(contour.path()).offsetBy(dx: rect.midX, dy: rect.minY)
    }
}
