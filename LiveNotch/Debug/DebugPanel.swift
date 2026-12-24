#if DEBUG
import AppKit
import LiveNotchCore
import SwiftUI

/// Fakes any event on all islands. Exists only in Debug builds and is not translated.
@MainActor
final class DebugPanel {
    private let center: IslandCenter
    private let keys: MediaKeys
    private let demo: NotchDemo
    private let journal = KeyJournal()
    private var window: NSWindow?

    init(center: IslandCenter, keys: MediaKeys, demo: NotchDemo) {
        self.center = center
        self.keys = keys
        self.demo = demo
        keys.seen = { [journal] sighting in DispatchQueue.main.async { journal.add(sighting) } }
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        window.orderFrontRegardless()
    }

    private func makeWindow() -> NSWindow {
        let window = PoliteWindow(
            contentRect: CGRect(x: 0, y: 0, width: 330, height: 760),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Live Notch Debug"
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentView = NSHostingView(rootView: DebugView(center: center, keys: keys, demo: demo, journal: journal))
        window.center()
        return window
    }
}

private struct DebugView: View {
    let center: IslandCenter
    let keys: MediaKeys
    let demo: NotchDemo
    let journal: KeyJournal
    @Bindable private var clock = IslandClock.shared
    @State private var level = 0.5
    @State private var isShaking = false

    var body: some View {
        Form {
            Section {
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in status }
            }
            Section {
                Picker(selection: $clock.slowdown) {
                    Text(verbatim: "1x").tag(1.0)
                    Text(verbatim: "3x").tag(3.0)
                    Text(verbatim: "10x").tag(10.0)
                } label: { Text(verbatim: "Slow motion") }
                .pickerStyle(.segmented)
                row("Motion", [("Hover", .preview(.hover)), ("Open", .preview(.open)), ("Click", .clicked), ("Close", .clickedOutside)])
                button("Interrupt 100 times", action: shake).disabled(isShaking)
            }
            Section {
                ForEach(ActivityKind.allCases, id: \.self) { kind in
                    row(kind.rawValue, [("Start", .activityStarted(kind)), ("Change", .activityChanged(kind)), ("End", .activityEnded(kind))])
                }
                row("Permission", [("Ask", .attentionRequested), ("Answer", .attentionResolved)])
                row("Short", [("Peek", .overlay(.peek(.nowPlaying), seconds: 3))])
                HStack {
                    Text(verbatim: "Notice")
                    Spacer()
                    button("Battery") { demo.tell(.battery) }
                    button("Device") { demo.tell(.device) }
                    button("Focus") { demo.tell(.focus) }
                }
            }
            Section {
                ForEach(HUD.Kind.allCases, id: \.self) { kind in
                    HStack {
                        Text(verbatim: kind.rawValue)
                        Spacer()
                        button("-") { press(kind, by: -1.0 / 16) }
                        button("+") { press(kind, by: 1.0 / 16) }
                    }
                }
            }
            Section {
                row("Swipe", SwipeDirection.allCases.map { ($0.rawValue, .swiped($0)) })
                row("Away", [("Hide", .concealed(true)), ("Show", .concealed(false))])
            }
            Section { KeyJournalView(keys: keys, journal: journal) }
        }
        .formStyle(.grouped)
        .controlSize(.small)
    }

    @ViewBuilder private var status: some View {
        ForEach(Array(center.islands.enumerated()), id: \.offset) { index, island in
            let state = island.model.state
            VStack(alignment: .leading) {
                Text(verbatim: "\(index): \(state.phase.rawValue)\(state.isPointerInside ? ", pointer" : "")\(state.holdsKeyboard ? ", keyboard" : "")")
                Text(verbatim: "frames \(island.drawnFrames)\(island.presentation.isMoving ? ", moving" : "")")
            }
            .monospaced()
        }
    }

    private func row(_ title: String, _ events: [(String, IslandEvent)]) -> some View {
        HStack {
            Text(verbatim: title)
            Spacer()
            ForEach(events, id: \.0) { name, event in button(name) { center.send(event) } }
        }
    }

    private func button(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(verbatim: title) }
    }

    private func press(_ kind: HUD.Kind, by step: Double) {
        let next = min(max(level + step, 0), 1)
        let limit: HUD.Limit? = next == level ? (step > 0 ? .upper : .lower) : nil
        level = next
        center.send(.overlay(.hud(HUD(kind: kind, level: next, limit: limit)), seconds: 1.2))
    }

    /// Turns the island around long before it can come to rest.
    private func shake() {
        isShaking = true
        Task {
            for turn in 0..<100 {
                switch turn % 4 {
                case 0: center.send(.clicked)
                case 1: center.send(.overlay(.hud(HUD(kind: .volume, level: Double(turn) / 100)), seconds: 1))
                case 2: center.send(.clickedOutside)
                default: center.send(turn % 8 == 3 ? .activityStarted(.nowPlaying) : .activityEnded(.nowPlaying))
                }
                try? await IslandClock.shared.wait(.random(in: 0.03...0.18))
            }
            center.send(.clickedOutside)
            center.send(.activityEnded(.nowPlaying))
            isShaking = false
        }
    }
}
#endif
