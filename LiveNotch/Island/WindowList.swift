import CoreGraphics
import Foundation
import LiveNotchCore

extension WindowGlance {
    /// Everything on all displays right now, the front windows first.
    static func onScreen() -> [WindowGlance] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[CFString: Any]] ?? []
        return list.compactMap { window in
            guard let owner = window[kCGWindowOwnerName] as? String, let layer = window[kCGWindowLayer] as? Int,
                  let bounds = window[kCGWindowBounds] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds)
            else { return nil }
            return WindowGlance(
                owner: owner, layer: layer, frame: frame,
                app: window[kCGWindowOwnerPID] as? Int32 ?? 0, alpha: window[kCGWindowAlpha] as? Double ?? 1
            )
        }
    }
}
