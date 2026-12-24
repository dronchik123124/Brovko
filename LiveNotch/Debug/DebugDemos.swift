#if DEBUG
import AppKit
import LiveNotchCore
import SwiftUI

/// Many demonstrations side by side, to look over all of them in a minute.
@MainActor
enum DebugDemos {
    private static var window: NSWindow?

    static func show(_ demos: [Demo], columns: Int, settings: AppSettings, agents: AgentModel) {
        window?.close()
        let rows = stride(from: 0, to: demos.count, by: columns).map { Array(demos[$0..<min($0 + columns, demos.count)]) }
        let sheet = VStack(alignment: .leading, spacing: 12) {
            ForEach(rows, id: \.self) { row in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(row, id: \.self) { demo in
                        VStack(spacing: 4) {
                            DemoView(demo: demo, title: "Look")
                            Text(verbatim: demo.rawValue).font(.system(size: 11))
                        }
                        .frame(width: StageView.width)
                    }
                }
            }
        }
        .padding(12)
        .environment(settings)
        .environment(agents)
        .localized(by: settings.localizer)
        let view = NSHostingView(rootView: sheet)
        view.frame.size = view.fittingSize
        let next = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        next.isReleasedWhenClosed = false
        next.title = "Demos"
        next.contentView = view
        next.center()
        next.orderFrontRegardless()
        window = next
    }
}
#endif
