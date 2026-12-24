import Observation

/// Reads a value and hands it over, now and after every change. This is how AppKit parts,
/// which have no views to refresh, follow the settings. Only what `read` touches is followed,
/// so `apply` is free to look at anything without starting a loop.
@MainActor
final class ObservedUpdate<Value> {
    private let read: @MainActor () -> Value
    private let apply: @MainActor (Value) -> Void

    init(_ read: @escaping @MainActor () -> Value, apply: @escaping @MainActor (Value) -> Void) {
        self.read = read
        self.apply = apply
        track()
    }

    private func track() {
        let value = withObservationTracking(read) { [weak self] in
            Task { @MainActor in self?.track() }
        }
        apply(value)
    }
}
