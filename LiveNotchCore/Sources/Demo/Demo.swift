/// Everything the settings can show on the small stage, next to the words about it.
public enum Demo: String, CaseIterable, Sendable {
    case fullscreen, video, missionControl, screenCapture, drawnNotch
    case outline, haptics, hoverOpen, idle
    case naturalSwipes, swipeOpen, swipePages, swipeAway, swipeTracks

    case power, charged, lowPower, lowBattery
    case deviceConnected, deviceDisconnected, deviceLow
    case focusOn, focusOff, focusName, focusWave

    case volume, volumeKeys, volumePercent, brightness, brightnessKeys, brightnessPercent, keyboardLight, limit

    case nowPlaying, afterPause, wave, coverTurn, behindPlayer, cleanTitles, newTrack
    case calendar, eventSoon, eventStart, eventNames
    case sessions, sessionAsks, sessionDone, sessionFails, sessionLeaves, sessionReturns, projectNames, helpers, plan

    public var script: DemoScript {
        switch self {
        case .fullscreen, .video, .missionControl, .screenCapture, .drawnNotch: place
        case .outline, .haptics, .hoverOpen, .idle: behaviour
        case .naturalSwipes, .swipeOpen, .swipePages, .swipeAway, .swipeTracks: gesture
        case .power, .charged, .lowPower, .lowBattery, .deviceConnected, .deviceDisconnected, .deviceLow: notice
        case .focusOn, .focusOff, .focusName, .focusWave: focus
        case .volume, .volumeKeys, .volumePercent, .brightness, .brightnessKeys, .brightnessPercent, .keyboardLight, .limit: indicator
        case .nowPlaying, .afterPause, .wave, .coverTurn, .behindPlayer, .cleanTitles, .newTrack: music
        case .calendar, .eventSoon, .eventStart, .eventNames: event
        case .sessions, .sessionAsks, .sessionDone, .sessionFails, .sessionLeaves, .sessionReturns, .projectNames, .helpers, .plan: session
        }
    }

    private var place: DemoScript {
        switch self {
        case .video:
            DemoScript([.music(.play)], rest: 1.6, [
                (0.9, .scene(.video)), (1.5, .pointer(.notch)), (0.6, .swipe(.right)), (1.7, .pointer(.away)), (1.2, .scene(.desktop)),
            ])
        case .missionControl:
            DemoScript([.music(.play)], rest: 1.5, [(1, .scene(.missionControl)), (2.2, .scene(.desktop))])
        case .screenCapture:
            DemoScript([.music(.play), .turn(false)], toggle: .screenCapture, rest: 1, [
                (0.8, .photograph), (2.6, .turn(true)), (0.7, .photograph), (2.8, .turn(false)),
            ])
        case .drawnNotch:
            DemoScript([.turn(false)], toggle: .drawnNotch, rest: 1, [
                (0.7, .pointer(.notch)), (1.7, .pointer(.away)), (1.1, .turn(true)), (0.9, .pointer(.notch)), (1.5, .pointer(.away)), (1, .turn(false)),
            ])
        default:
            DemoScript([.music(.play)], rest: 1.5, [(1, .scene(.fullscreen)), (2.2, .scene(.desktop))])
        }
    }

    private var behaviour: DemoScript {
        switch self {
        case .outline:
            DemoScript([.turn(false)], toggle: .outline, rest: 1.3, [
                (0.5, .pointer(.notch)), (0.6, .click), (0.2, .pointer(.card)), (1.4, .turn(true)), (1.8, .turn(false)), (1, .pointer(.away)),
            ])
        case .haptics:
            DemoScript(rest: 1.3, [(0.6, .pointer(.notch)), (1, .swipe(.down)), (1.7, .swipe(.up)), (1, .pointer(.away))])
        case .hoverOpen:
            DemoScript(rules: Self.rules { $0.expandOnHover = true }, rest: 1.6, [(0.6, .pointer(.notch)), (2.6, .pointer(.away))])
        default:
            DemoScript(
                [.island(.contentChanged(.nowPlaying, isThere: true)), .island(.contentChanged(.calendar, isThere: true))],
                rules: Self.rules { $0.idle = .duo }, rest: 1.6,
                [(0.5, .pointer(.notch)), (0.6, .click), (0.2, .pointer(.card)), (2.8, .pointer(.away))]
            )
        }
    }

    private var gesture: DemoScript {
        switch self {
        case .naturalSwipes:
            DemoScript([.turn(true)], toggle: .naturalSwipes, rest: 0.9, [
                (0.5, .pointer(.notch)), (0.6, .swipe(.down)), (1.4, .swipe(.up)), (1.1, .turn(false)),
                (0.8, .swipe(.down)), (1.4, .swipe(.up)), (1, .pointer(.away)), (0.5, .turn(true)),
            ])
        case .swipePages:
            DemoScript([.music(.play), .island(.contentChanged(.calendar, isThere: true)), .island(.activityStarted(.calendar))], rest: 1.2, [
                (0.5, .pointer(.notch)), (0.6, .swipe(.down)), (1.5, .swipe(.down)), (1.7, .swipe(.down)), (1.5, .swipe(.up)), (0.9, .pointer(.away)),
            ])
        case .swipeAway:
            DemoScript([.session(.works)], rest: 1.2, [
                (0.5, .pointer(.notch)), (0.6, .swipe(.up)), (1.5, .swipe(.right)), (1.5, .swipe(.left)), (1.5, .swipe(.right)), (1.3, .pointer(.away)),
            ])
        case .swipeTracks:
            DemoScript([.music(.play)], rest: 1.4, [
                (0.5, .pointer(.notch)), (0.6, .swipe(.left)), (2.2, .swipe(.right)), (2.4, .pointer(.away)),
            ])
        default:
            DemoScript(rest: 1.2, [(0.5, .pointer(.notch)), (0.6, .swipe(.down)), (1.8, .swipe(.up)), (1, .pointer(.away))])
        }
    }

    private var notice: DemoScript {
        switch self {
        case .charged: DemoScript(rest: 4.2, [(0.5, .battery(.charged, level: 100))])
        case .lowPower: DemoScript(rest: 4.2, [(0.5, .battery(.lowPowerOn, level: 38)), (4, .battery(.lowPowerOff, level: 38))])
        case .lowBattery: DemoScript(rest: 4.2, [(0.5, .battery(.low, level: 20)), (4, .battery(.low, level: 5))])
        case .deviceConnected:
            DemoScript(rest: 4.4, [(0.5, .device(.airPodsPro, .connected)), (4.4, .device(.keyboard, .connected))])
        case .deviceDisconnected: DemoScript(rest: 4.4, [(0.5, .device(.airPodsMax, .disconnected))])
        case .deviceLow: DemoScript(rest: 4.4, [(0.5, .device(.mouse, .low))])
        default: DemoScript(rest: 4.2, [(0.5, .battery(.pluggedIn, level: 64)), (4, .battery(.unplugged, level: 64))])
        }
    }

    private var focus: DemoScript {
        switch self {
        case .focusOff: DemoScript(rest: 4, [(0.5, .focus(.work, isOn: false))])
        case .focusName:
            DemoScript([.turn(true)], toggle: .focusName, rest: 2, [
                (0.5, .focus(.work, isOn: true, seconds: 6)), (2.2, .turn(false)), (2, .turn(true)),
            ])
        case .focusWave:
            DemoScript([.music(.play)], rest: 4, [(0.9, .focus(.work, isOn: true, seconds: 2.4)), (5, .focus(.work, isOn: false, seconds: 2.4))])
        default: DemoScript(rest: 4, [(0.5, .focus(.work, isOn: true)), (4, .focus(.sleep, isOn: true))])
        }
    }

    private var indicator: DemoScript {
        func keys(_ kind: HUD.Kind, _ levels: [Double]) -> [(pause: Double, action: DemoAction)] {
            levels.enumerated().map { ($0.offset == 0 ? 0.6 : 0.34, .press(HUD(kind: kind, level: $0.element))) }
        }
        func comparing(_ kind: HUD.Kind, _ toggle: DemoToggle) -> DemoScript {
            DemoScript([.turn(false)], toggle: toggle, rest: 1, keys(kind, [0.44, 0.5]) + [(2.5, .turn(true))] + keys(kind, [0.56, 0.62]) + [(2.5, .turn(false))])
        }
        return switch self {
        case .volumeKeys: comparing(.volume, .volumeKeys)
        case .volumePercent: comparing(.volume, .volumePercent)
        case .brightnessKeys: comparing(.brightness, .brightnessKeys)
        case .brightnessPercent: comparing(.brightness, .brightnessPercent)
        case .brightness: DemoScript(rest: 2.6, keys(.brightness, [0.5, 0.56, 0.62, 0.68]))
        case .keyboardLight: DemoScript(rest: 2.6, keys(.keyboardLight, [0.3, 0.45, 0.6]))
        case .limit:
            DemoScript(rest: 2.6, keys(.volume, [0.88, 0.94, 1]) + Array(repeating: (0.42, .press(HUD(kind: .volume, level: 1, limit: .upper))), count: 3))
        default: DemoScript(rest: 2.6, keys(.volume, [0.44, 0.5, 0.56, 0.62]))
        }
    }

    private var music: DemoScript {
        switch self {
        case .afterPause:
            DemoScript([.music(.play)], rest: 1.8, [(1, .music(.pause)), (2.4, .island(.activityEnded(.nowPlaying))), (1.4, .music(.play))])
        case .wave: DemoScript([.music(.play), .turn(true)], toggle: .wave, rest: 1.4, [(1.6, .turn(false)), (1.8, .turn(true))])
        case .coverTurn:
            DemoScript([.music(.play)], rest: 1.4, [
                (0.5, .pointer(.notch)), (0.6, .click), (0.2, .pointer(.card)), (1.2, .music(.next)), (1.7, .music(.previous)), (1.8, .pointer(.away)),
            ])
        case .behindPlayer: DemoScript([.music(.play)], rest: 1.6, [(1, .scene(.player)), (2.2, .scene(.desktop)), (0, .music(.play))])
        case .cleanTitles:
            DemoScript([.music(.playVideo), .turn(false)], toggle: .cleanTitles, rest: 2.2, [
                (0.5, .island(.overlay(.peek(.nowPlaying), seconds: 6))), (2.2, .turn(true)), (2.2, .turn(false)),
            ])
        case .newTrack: DemoScript([.music(.play)], rest: 3.4, [(0.9, .music(.next)), (3.6, .music(.previous))])
        default:
            DemoScript(rest: 1.2, [
                (0.6, .music(.play)), (1.6, .pointer(.notch)), (0.6, .click), (0.2, .pointer(.card)), (2.6, .pointer(.away)), (1.4, .music(.stop)),
            ])
        }
    }

    private var event: DemoScript {
        let over: [(pause: Double, action: DemoAction)] = [
            (0, .island(.activityEnded(.calendar))), (0, .island(.contentChanged(.calendar, isThere: false))),
        ]
        return switch self {
        case .eventSoon: DemoScript(rest: 1, [(0.6, .event(.soon)), (5.4, .island(.activityEnded(.calendar)))] + over)
        case .eventStart: DemoScript(rest: 1, [(0.6, .event(.started)), (5.4, .island(.activityEnded(.calendar)))] + over)
        case .eventNames:
            DemoScript([.turn(true)], toggle: .eventNames, rest: 1, [
                (0.5, .event(.soon, seconds: 6)), (2.2, .turn(false)), (2, .turn(true)), (2.8, .island(.activityEnded(.calendar))),
            ] + over)
        default:
            DemoScript(rest: 1, [
                (0.6, .event(.soon)), (4.6, .pointer(.notch)), (0.6, .click), (0.2, .pointer(.card)), (2.4, .pointer(.away)), (1.4, .island(.activityEnded(.calendar))),
            ] + over)
        }
    }

    private var session: DemoScript {
        switch self {
        case .sessionAsks: DemoScript([.session(.works)], rest: 1.6, [(1, .session(.asks)), (4, .session(.works))])
        case .sessionDone: DemoScript([.session(.works)], rest: 1.6, [(1, .session(.done)), (4, .session(.works))])
        case .sessionFails: DemoScript([.session(.works)], rest: 1.6, [(1, .session(.fails)), (4, .session(.works))])
        case .sessionLeaves:
            DemoScript([.session(.works)], rest: 1.6, [
                (1, .session(.done)), (4, .session(.waits)), (2.2, .session(.sleeps)), (2.2, .session(.hides)), (1.5, .session(.works)),
            ])
        case .sessionReturns:
            DemoScript([.session(.hides)], rest: 1.4, [
                (0.6, .pointer(.notch)), (0.6, .click), (0.2, .pointer(.card)), (2, .pointer(.away)), (1.4, .pointer(.notch)),
                (0.7, .swipe(.right)), (1.6, .pointer(.away)), (1.4, .session(.hides)),
            ])
        case .projectNames:
            DemoScript([.session(.works), .turn(true)], toggle: .projectNames, rest: 1.4, [
                (0.6, .session(.asks)), (0, .island(.overlay(.peek(.agentSessions), seconds: 6))), (2.2, .turn(false)), (2, .turn(true)), (2.8, .session(.works)),
            ])
        case .helpers: DemoScript([.session(.helpers), .turn(true)], toggle: .helpers, rest: 1.2, [(1.8, .turn(false)), (1.8, .turn(true))])
        case .plan:
            DemoScript([.session(.plan), .turn(true)], toggle: .plan, rest: 1.4, [
                (0.5, .pointer(.notch)), (0.6, .click), (0.2, .pointer(.card)), (1.6, .turn(false)), (1.8, .turn(true)), (1.6, .pointer(.away)),
            ])
        default:
            DemoScript(rest: 1.2, [
                (0.5, .session(.works)), (2.2, .session(.asks)), (4, .session(.works)), (2, .session(.done)), (4, .session(.ends)),
            ])
        }
    }

    private static func rules(_ change: (inout IslandRules) -> Void) -> IslandRules {
        var rules = IslandRules()
        change(&rules)
        return rules
    }
}
