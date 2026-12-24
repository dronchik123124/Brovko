/// Decides which changes of the Focus are news.
public struct FocusWatcher: Sendable {
    /// Going from one Focus to another may look like an end and a beginning. The end waits this long for a beginning.
    static let patience = 1.0

    public private(set) var mode: FocusMode?
    public private(set) var nextCheck: Double?
    private var hasBegun = false

    public init() {}

    /// What was on before Live Notch started is not news. Nothing changes if macOS has already told something newer.
    public mutating func begin(with mode: FocusMode?) {
        guard !hasBegun else { return }
        hasBegun = true
        self.mode = mode
    }

    public mutating func receive(_ new: FocusMode?, at time: Double) -> FocusNews? {
        hasBegun = true
        guard let new else {
            if mode != nil, nextCheck == nil { nextCheck = time + Self.patience }
            return nil
        }
        nextCheck = nil
        guard new != mode else { return nil }
        mode = new
        return FocusNews(mode: new, isOn: true)
    }

    public mutating func check(at time: Double) -> FocusNews? {
        guard let nextCheck, time >= nextCheck, let old = mode else { return nil }
        self.nextCheck = nil
        mode = nil
        return FocusNews(mode: old, isOn: false)
    }
}
