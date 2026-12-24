import SwiftUI

/// Which page is open. Lives outside of the window, so that a page can be chosen before it appears.
@MainActor
@Observable
final class SettingsRoute {
    var page = SettingsPage.general
}

struct SettingsView: View {
    @Environment(UpdateCenter.self) private var updates
    let route: SettingsRoute

    static let size = CGSize(width: 620, height: 690)
    static let minimumHeight: CGFloat = 400
    private static let sidebarWidth: CGFloat = 225
    private static let headerHeight: CGFloat = 52
    private static let buttonsHeight: CGFloat = 44

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: Self.sidebarWidth)
            Rectangle().fill(.primary.opacity(0.1)).frame(width: 1)
            content
        }
        // Window managers do not ask how wide it may be
        .frame(minWidth: Self.size.width, maxWidth: .infinity, maxHeight: .infinity)
        .background(WindowMaterial())
        .ignoresSafeArea()
    }

    private var page: SettingsPage { route.page }

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(SettingsPage.sections) { section in
                    if let title = section.title {
                        LText(title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 9)
                            .padding(.top, 14)
                            .padding(.bottom, 4)
                            .accessibilityAddTraits(.isHeader)
                    }
                    ForEach(section.pages) { item in
                        SidebarItem(page: item, isChosen: page == item, hasNews: item == .about && updates.newer != nil) { route.page = item }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 48)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.never)
        .mask { FadingEdge(height: Self.buttonsHeight) }
        // In a short window the rows slide under the window buttons, and a click there is meant for the buttons
        .overlay(alignment: .top) { Color.clear.frame(height: Self.buttonsHeight).contentShape(Rectangle()) }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                switch page {
                case .general: GeneralPage()
                case .motion: MotionPage()
                case .display: DisplayPage()
                case .sound: SoundPage()
                case .nowPlaying: NowPlayingPage()
                case .agentSessions: AgentSessionsPage()
                case .battery: BatteryPage()
                case .connectivity: ConnectivityPage()
                case .focus: FocusPage()
                case .calendar: CalendarPage()
                case .about: AboutPage()
                case .lockScreen: EmptyView()
                }
            }
            .padding(.horizontal, 17)
            .padding(.top, Self.headerHeight)
            .padding(.bottom, 17)
        }
        .id(page)
        .mask { FadingEdge(height: Self.headerHeight) }
        .overlay(alignment: .topLeading) {
            HStack(spacing: 9) {
                PageIcon(page: page)
                LText(page.title).font(.system(size: 15, weight: .semibold))
            }
            .padding(.leading, 17)
            .frame(height: Self.headerHeight - 4)
            .accessibilityAddTraits(.isHeader)
            // Rows that slid under the title cannot be seen, so they should not take clicks either
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
    }
}

private struct SidebarItem: View {
    let page: SettingsPage
    let isChosen: Bool
    let hasNews: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 6) {
                PageIcon(page: page)
                    .padding(.trailing, 2)
                    .saturation(page.isReady ? 1 : 0)
                LText(page.title)
                    .font(.system(size: 13))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                if hasNews {
                    Circle().fill(.tint).frame(width: 7, height: 7).accessibilityLabel(localized: "Update available")
                }
                if !page.isReady {
                    LText("Soon")
                        .font(.system(size: 9, weight: .semibold))
                        .fixedSize()
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .overlay { Capsule().strokeBorder(.primary.opacity(0.3)) }
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 36)
            .background(.primary.opacity(isChosen ? 0.09 : 0), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!page.isReady)
        .opacity(page.isReady ? 1 : 0.5)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// Rows dissolve as they slide under the title instead of being cut by a line.
private struct FadingEdge: View {
    let height: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.6),
                    .init(color: .black.opacity(0.15), location: 0.8),
                    .init(color: .black, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: height)
            Color.black
        }
    }
}

private struct WindowMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
