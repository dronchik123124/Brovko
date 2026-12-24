import AppKit
import SwiftUI

/// The list of sound outputs. A menu of AppKit, because it tells when it is closed and the card has to stay open until then.
@MainActor
final class OutputMenu: NSObject {
    private let outputs: OutputList
    private let localizer: Localizer
    private let devices: [OutputList.Device]

    init(outputs: OutputList, localizer: Localizer) {
        self.outputs = outputs
        self.localizer = localizer
        devices = outputs.all
    }

    /// Comes back when the menu is closed.
    func popUp(under view: NSView) {
        let menu = NSMenu()
        for (index, device) in devices.enumerated() {
            let item = NSMenuItem(title: device.name, action: #selector(choose), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.image = NSImage(systemSymbolName: device.symbol, accessibilityDescription: nil)
            // macOS 27 hides pictures in menus, and here they tell the headphones from the speakers
            if #available(macOS 27, *) { item.preferredImageVisibility = .visible }
            item.state = device.object == outputs.current?.object ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let settings = NSMenuItem(title: localizer("Sound Settings..."), action: #selector(openSettings), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.isFlipped ? view.bounds.maxY + 4 : -4), in: view)
    }

    @objc private func choose(_ item: NSMenuItem) { outputs.choose(devices[item.tag]) }
    @objc private func openSettings() { outputs.openSettings() }
}

/// Where a menu of AppKit has to appear.
@MainActor
final class MenuPlace {
    fileprivate weak var view: NSView?
    /// The items of a menu do not keep the object that hears their clicks.
    private var menu: OutputMenu?

    func open(_ menu: OutputMenu) {
        self.menu = menu
        if let view { menu.popUp(under: view) }
    }
}

struct MenuAnchor: NSViewRepresentable {
    let place: MenuPlace

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        place.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { place.view = view }
}
