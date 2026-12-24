import LiveNotchCore
import SwiftUI

/// The closed island while something goes on: one picture on each side of the camera.
struct CompactContent: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        Group {
            switch content.compact {
            case .nowPlaying: MusicCompact()
            case .agentSessions: AgentCompact()
            case .calendar: CalendarCompact()
            case nil: EmptyView()
            }
        }
        .transition(.opacity)
        .animation(.easeInOut(duration: Motion.fade), value: content.compact)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}

/// What a peek says under the closed island.
struct LineContent: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        Group {
            switch content.line {
            case .nowPlaying: MusicLine()
            case .agentSessions: AgentLine()
            case .calendar, nil: EmptyView()
            }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}

struct PageContent: View {
    let page: CardPage

    var body: some View {
        switch page {
        case .clock: ClockCard()
        case .activity(.nowPlaying): MusicCard()
        case .activity(.agentSessions): AgentCard()
        case .activity(.calendar): CalendarCard()
        case .duo: DuoCard()
        }
    }
}
