#if DEBUG
import LiveNotchCore
import SwiftUI

/// Remembers what the media keys of this keyboard really send. It hears them only while the tap is in place.
@MainActor
@Observable
final class KeyJournal {
    struct Line: Identifiable {
        let id: Int
        let text: String
    }

    private(set) var lines: [Line] = []
    @ObservationIgnored private var count = 0
    private static let length = 12

    func add(_ sighting: MediaKeyTap.Sighting) {
        count += 1
        let text = "\(Date.now.formatted(.dateTime.minute().second().secondFraction(.fractional(2)))) \(Self.describe(sighting))"
        lines = Array(([Line(id: count, text: text)] + lines).prefix(Self.length))
        Log.app.debug("Key \(text, privacy: .public)")
    }

    func clear() { lines = [] }

    private static func describe(_ sighting: MediaKeyTap.Sighting) -> String {
        let end = sighting.isTaken ? "taken" : "left"
        guard let press = MediaKeyPress(subtype: sighting.subtype, data: sighting.data, flags: sighting.flags) else {
            return "subtype \(sighting.subtype), data 0x\(String(sighting.data, radix: 16)), \(end)"
        }
        let names: [(MediaKeyPress.Modifiers, String)] = [(.control, "^"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        let modifiers = names.filter { press.modifiers.contains($0.0) }.map(\.1).joined()
        return "\(modifiers)\(press.key) \(press.isDown ? press.isRepeat ? "again" : "down" : "up"), \(end)"
    }
}

struct KeyJournalView: View {
    let keys: MediaKeys
    let journal: KeyJournal

    var body: some View {
        HStack {
            Text(verbatim: "Keys: \(keys.access)\(keys.isFailed ? ", failed" : "")")
            Spacer()
            Button { journal.clear() } label: { Text(verbatim: "Clear") }
        }
        ForEach(journal.lines) { line in
            Text(verbatim: line.text).monospaced().font(.system(size: 10))
        }
    }
}
#endif
