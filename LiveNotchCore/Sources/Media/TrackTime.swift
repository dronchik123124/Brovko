import Foundation

/// "3:07" or "1:02:45", the way players write it in every language.
public enum TrackTime {
    public static func text(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds < 360_000 else { return "" }
        let whole = Int(max(0, seconds))
        let minutes = whole / 60 % 60
        return whole >= 3600
            ? String(format: "%d:%02d:%02d", whole / 3600, minutes, whole % 60)
            : String(format: "%d:%02d", minutes, whole % 60)
    }
}
