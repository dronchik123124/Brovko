import LiveNotchCore
import SwiftUI

/// What the page shows about the players themselves, next to the settings.
struct MusicPageModels {
    let music: MusicModel
    let hub: MediaHub
    let automation: Automation
}

struct NowPlayingPage: View {
    @Environment(AppSettings.self) private var settings
    @Environment(MediaHub.self) private var hub

    var body: some View {
        @Bindable var settings = settings

        SettingsCard {
            ToggleRow("Now Playing", note: "Shows music and videos from any app that macOS knows about.", demo: .nowPlaying, isOn: $settings.preferences.music.isOn)
            if settings.preferences.music.isOn {
                RowDivider()
                SliderRow(
                    "Stay after a pause", note: "How long a paused track stays beside the camera before the island lets it go.", demo: .afterPause,
                    value: $settings.preferences.music.idleDuration, in: MusicSettings.idleRange, step: 1, dots: 7,
                    text: "\(Int(settings.preferences.music.idleDuration)) s"
                )
            }
        }

        if settings.preferences.music.isOn {
            look($settings.preferences.music)
            extraButton($settings.preferences.music)
            newTrack($settings.preferences.music)
            source($settings.preferences.music)
        }
    }

    private func look(_ music: Binding<MusicSettings>) -> some View {
        SettingsCard("Look") {
            HStack(spacing: 8) {
                ForEach(BarStyle.allCases, id: \.self) { style in
                    ChoiceTile(title(of: style), isChosen: music.wrappedValue.slider == style) {
                        music.wrappedValue.slider = style
                    } picture: {
                        IndicatorBar(level: 0.62, look: IndicatorLook(style: style, colors: BarColors(around: Self.sampleTint)))
                            .frame(width: 58, height: 5)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.black)
                    }
                }
            }
            .padding(10)
            RowDivider()
            LiveWaveRows(isOn: music.hearsSound)
            RowDivider()
            ToggleRow(
                "Wave on the closed island", note: "Small bars that move with the music on the other side of the camera.",
                demo: .wave, isOn: music.showsCompactWave
            )
            RowDivider()
            ToggleRow("Turn the cover over", note: "When the track changes, its cover turns over like a card.", demo: .coverTurn, isOn: music.turnsCover)
            RowDivider()
            ToggleRow(
                "Hide while the player is in front",
                note: "For a browser this means any of its windows, not only the tab that plays.",
                demo: .behindPlayer, isOn: music.hidesBehindPlayer
            )
            RowDivider()
            ToggleRow(
                "Hide extras in titles",
                note: "Leaves out words such as Official Video or Remastered that sites and players add to the name.",
                demo: .cleanTitles, isOn: music.cleansTitles
            )
        }
    }

    private func extraButton(_ music: Binding<MusicSettings>) -> some View {
        SettingsCard("Extra button") {
            HStack(spacing: 8) {
                ForEach(ExtraButton.allCases, id: \.self) { button in
                    ChoiceTile(title(of: button), isChosen: music.wrappedValue.extraButton == button) {
                        music.wrappedValue.extraButton = button
                    } picture: {
                        Image(systemName: symbol(of: button))
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .padding(10)
            if let note = note(on: music.wrappedValue.extraButton) {
                RowDivider()
                StatusRow(text: note)
            }
            if music.wrappedValue.extraButton == .favorite { AccessRow(player: .music) }
        }
    }

    private func newTrack(_ music: Binding<MusicSettings>) -> some View {
        SettingsCard("New track") {
            ToggleRow("Show its name", note: "The closed island grows for a moment and shows the title and the artist.", demo: .newTrack, isOn: music.peeks)
            if music.wrappedValue.peeks {
                RowDivider()
                SliderRow(
                    "Duration", value: music.peekDuration, in: MusicSettings.peekRange, step: 0.5, dots: 9,
                    text: "\(music.wrappedValue.peekDuration, specifier: "%.1f") s"
                )
            }
        }
    }

    private func source(_ music: Binding<MusicSettings>) -> some View {
        SettingsCard("Source") {
            ToggleRow(
                "Only Music and Spotify",
                note: "Asks these two directly instead of listening to all apps. Browsers and other players are not shown then.",
                isOn: music.asksPlayersDirectly
            )
            if hub.isAdapterBroken, !music.wrappedValue.asksPlayersDirectly {
                RowDivider()
                StatusRow(text: "This macOS does not tell Live Notch about all apps, so only Music and Spotify are shown.", isTrouble: true) {
                    Button(action: hub.tryAdapterAgain) { LText("Try again") }
                }
            }
            if hub.isAdapterBroken || music.wrappedValue.asksPlayersDirectly {
                ForEach(ScriptedPlayer.allCases, id: \.self) { AccessRow(player: $0) }
            }
        }
    }

    private static let sampleTint = BarColor(red: 1, green: 0.58, blue: 0.38)

    private func title(of style: BarStyle) -> LocalizedStringResource {
        switch style {
        case .monochrome: "Monochrome"
        case .colored: "Colored"
        case .gradient: "Gradient"
        }
    }

    private func title(of button: ExtraButton) -> LocalizedStringResource {
        switch button {
        case .favorite: "Favorite"
        case .shuffle: "Shuffle"
        case .repeats: "Repeat"
        case .copyLink: "Link"
        }
    }

    private func symbol(of button: ExtraButton) -> String {
        switch button {
        case .favorite: "star.fill"
        case .shuffle: "shuffle"
        case .repeats: "repeat"
        case .copyLink: "link"
        }
    }

    private func note(on button: ExtraButton) -> LocalizedStringResource? {
        switch button {
        case .shuffle, .repeats: nil
        case .favorite: "Works in Music. Other players get Shuffle or Repeat instead."
        case .copyLink:
            "Works in Spotify, Safari, Chrome and browsers made from it. In a browser Live Notch looks for the tab by its title, and macOS asks you about it on the first click. Other players get Shuffle or Repeat instead."
        }
    }
}

/// The live wave is the only thing here that listens, so it says what macOS will show.
private struct LiveWaveRows: View {
    @Environment(MusicModel.self) private var music
    @Binding var isOn: Bool

    private static let settings = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AudioCapture")

    var body: some View {
        if music.wave != nil {
            ToggleRow(
                "Live wave",
                note: "The bars follow the real sound of the player. macOS asks for your permission and shows a purple dot in the menu bar all this time. The sound is not recorded and goes nowhere.",
                isOn: $isOn
            )
            if isOn, music.isWaveDeaf {
                RowDivider()
                StatusRow(
                    text: "Only silence comes from the player. Live Notch may not have the permission to hear it: look under Privacy & Security, Screen & System Audio Recording.",
                    isTrouble: true
                ) {
                    Button {
                        if let settings = Self.settings { NSWorkspace.shared.open(settings) }
                    } label: { LText("Open") }
                }
                // The person comes back from there
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in music.hearAgain() }
            }
        } else {
            SettingsRow("Live wave") { LText("Needs macOS 14.4").foregroundStyle(.secondary) }
        }
    }
}

/// Whether Live Notch may control one player.
private struct AccessRow: View {
    @Environment(Automation.self) private var automation
    @Environment(Localizer.self) private var localizer
    let player: ScriptedPlayer

    var body: some View {
        RowDivider()
        row
            .task { await automation.check(player.rawValue) }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                Task { await automation.check(player.rawValue) }
            }
    }

    @ViewBuilder
    private var row: some View {
        switch automation.access(to: player.rawValue) {
        case .allowed: StatusRow(text: "Live Notch may control \(name).", symbol: "checkmark.circle.fill")
        case .notAsked:
            StatusRow(text: "Live Notch needs your permission to control \(name).", isTrouble: true) { grantButton }
        case .denied:
            StatusRow(
                text: "Live Notch may not control \(name). In System Settings turn it on under Privacy & Security, Automation.", isTrouble: true
            ) { grantButton }
        case .unknown: StatusRow(text: "Open \(name) to see whether Live Notch may control it.")
        }
    }

    private var grantButton: some View {
        Button { automation.grant(player.rawValue) } label: { LText("Grant") }
    }

    private var name: String { player == .music ? localizer("Music") : "Spotify" }
}
