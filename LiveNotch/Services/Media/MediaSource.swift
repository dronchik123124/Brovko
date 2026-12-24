import LiveNotchCore

/// Tells what plays on this Mac and passes orders to the player.
@MainActor
protocol MediaSource: AnyObject {
    var changed: (NowPlaying?) -> Void { get set }
    func start()
    func stop()
    func perform(_ order: MediaOrder)
    /// Somebody is about to look closely, so it is worth asking for what nobody tells by itself.
    func refresh()
}

extension MediaSource {
    func refresh() {}
}
