import SwiftUI

/// Every page of the settings window. The ones that are not built yet are listed but cannot be opened.
enum SettingsPage: String, CaseIterable, Identifiable {
    case general
    case motion
    case battery
    case connectivity
    case focus
    case display
    case sound
    case nowPlaying
    case calendar
    case agentSessions
    case lockScreen
    case about

    struct Section: Identifiable {
        let id: String
        let title: LocalizedStringResource?
        let pages: [SettingsPage]
    }

    static let sections = [
        Section(id: "app", title: nil, pages: [.general, .motion]),
        Section(id: "notifications", title: "Notifications", pages: [.battery, .connectivity, .focus, .display, .sound]),
        Section(id: "activities", title: "Live Activities", pages: [.nowPlaying, .calendar, .agentSessions, .lockScreen]),
        Section(id: "about", title: "Live Notch", pages: [.about]),
    ]

    var id: String { rawValue }

    var isReady: Bool { self != .lockScreen }

    var title: LocalizedStringResource {
        switch self {
        case .general: "General"
        case .motion: "Motion"
        case .battery: "Battery"
        case .connectivity: "Connectivity"
        case .focus: "Focus"
        case .display: "Display"
        case .sound: "Sound"
        case .nowPlaying: "Now Playing"
        case .calendar: "Calendar"
        case .agentSessions: "Agent Sessions"
        case .lockScreen: "Lock Screen"
        case .about: "About"
        }
    }

    /// Nothing for the page that has our own picture.
    var symbol: String? {
        switch self {
        case .general: "gearshape.fill"
        case .motion: "circle.bottomrighthalf.pattern.checkered"
        case .battery: "bolt.fill"
        case .connectivity: "headphones"
        case .focus: "moon.fill"
        case .display: "sun.max.fill"
        case .sound: "speaker.wave.2.fill"
        case .nowPlaying: "music.note"
        case .calendar: "calendar"
        case .agentSessions: nil
        case .lockScreen: "lock.fill"
        case .about: "info"
        }
    }

    var tint: Color {
        switch self {
        case .general: Color(red: 0.45, green: 0.47, blue: 0.52)
        case .motion: Color(red: 0.36, green: 0.42, blue: 0.95)
        case .battery: Color(red: 0.30, green: 0.70, blue: 0.36)
        case .connectivity: Color(red: 0.12, green: 0.60, blue: 0.72)
        case .focus: Color(red: 0.48, green: 0.36, blue: 0.86)
        case .display: Color(red: 0.95, green: 0.62, blue: 0.14)
        case .sound: Color(red: 0.88, green: 0.32, blue: 0.52)
        case .nowPlaying: Color(red: 0.91, green: 0.30, blue: 0.27)
        case .calendar: Color(red: 0.20, green: 0.52, blue: 0.92)
        case .agentSessions: Color(red: 0.76, green: 0.48, blue: 0.24)
        case .lockScreen: Color(red: 0.24, green: 0.25, blue: 0.29)
        case .about: Color(red: 0.45, green: 0.47, blue: 0.52)
        }
    }
}

struct PageIcon: View {
    let page: SettingsPage
    var size: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(page.tint.gradient)
            .frame(width: size, height: size)
            .overlay {
                picture
                    .font(.system(size: size * 0.52, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder private var picture: some View {
        if let symbol = page.symbol {
            Image(systemName: symbol)
        } else {
            Image(nsImage: NotchIcon.image()).resizable().frame(width: size * 0.68, height: size * 0.68)
        }
    }
}
