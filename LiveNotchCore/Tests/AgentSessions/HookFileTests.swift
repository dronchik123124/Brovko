import Foundation
import Testing
@testable import LiveNotchCore

struct HookFileTests {
    private let file = HookFile(helper: "Library/Application Support/LiveNotch/bin/livenotch-hook")
    private let events = HookEvent.allCases

    /// The kind of file that people really have: hooks of another tool, their own order and an odd number.
    private static let settings = """
    {
      "model": "sonnet",
      "hooks": {
        "PostToolUse": [
          {
            "matcher": "mcp__Other_Tool__.*",
            "hooks": [
              {
                "type": "command",
                "command": "'/Applications/Other.app/hook' --post \\u0027x\\u0027",
                "timeout": 5
              }
            ]
          }
        ],
        "Stop": [
          { "hooks": [{ "type": "command", "command": "say done" }] }
        ]
      },
      "cleanupPeriodDays": 1e2,
      "theme": "dark"
    }

    """

    private func json(_ data: Data) throws -> NSDictionary {
        try #require(try JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    @Test(arguments: [
        settings, "{}", "{\n}\n", #"{"model":"opus"}"#, "{\n\t\"hooks\": {\n\t\t\"Stop\": [\n\t\t]\n\t}\n}",
        #"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"a"}]}]},"z":[1,2]}"#, "{ \"hooks\" : { } }", "\u{FEFF}{ }",
    ])
    func addsOneGroupForEachEventAndTakesThemOutAgain(text: String) throws {
        let before = Data(text.utf8)
        let connected = try file.connecting(events, in: before)
        #expect(try file.connectedEvents(in: connected) == Set(events))
        let hooks = try #require(try json(connected)["hooks"] as? [String: [[String: Any]]])
        #expect(Set(hooks.keys) == Set(events.map(\.rawValue)))

        let after = try file.disconnecting(connected)
        #expect(try file.connectedEvents(in: after) == [])
        let old = try json(before)
        for (key, value) in try json(after) where key as? String != "hooks" { #expect((value as? NSObject) == old[key] as? NSObject) }
        #expect(try json(after).count >= old.count - 1)
    }

    @Test func everyOtherByteStays() throws {
        let before = Data(Self.settings.utf8)
        let connected = try file.connecting(events, in: before)
        #expect(try file.disconnecting(connected) == before)
        // Only new lines, apart from the commas that they need
        let old = Self.settings.split(separator: "\n").map { $0.trimmingSuffix(",") }
        var rest = String(decoding: connected, as: UTF8.self).split(separator: "\n").map { $0.trimmingSuffix(",") }[...]
        for line in old {
            let index = try #require(rest.firstIndex(of: line), "\(line) is gone")
            rest = rest[(index + 1)...]
        }
    }

    @Test func aSecondTimeChangesNothing() throws {
        let once = try file.connecting(events, in: Data(Self.settings.utf8))
        #expect(try file.connecting(events, in: once) == once)
        let fewer = try file.connecting([.stop, .sessionStart], in: once)
        #expect(try file.connectedEvents(in: fewer) == [.stop, .sessionStart])
        #expect(try file.disconnecting(fewer) == Data(Self.settings.utf8))
    }

    /// What Claude Code, another tool or the person may do to a file with our hooks in it.
    @Test func whatOthersWriteAroundOurHooksDoesNotMakeThemOld() throws {
        let connected = String(decoding: try file.connecting(events, in: Data("{}".utf8)), as: UTF8.self)
        let end = try #require(connected.lastIndex(of: "}"))
        let withKey = connected[..<end].trimmingCharacters(in: .newlines) + ",\n  \"model\": \"opus\"\n}\n"
        #expect(try file.isUpToDate(with: events, in: Data(withKey.utf8)))

        var settings = try #require(try json(Data(withKey.utf8)) as? [String: Any])
        var hooks = try #require(settings["hooks"] as? [String: [[String: Any]]])
        hooks["Stop"]?.append(["matcher": "", "hooks": [["type": "command", "command": "say done"]]])
        // Some versions write the empty matcher that means everything
        hooks["PreToolUse"]?[0]["matcher"] = ""
        settings["hooks"] = hooks
        let rewritten = try JSONSerialization.data(withJSONObject: settings, options: .sortedKeys)
        #expect(try file.isUpToDate(with: events, in: rewritten))
        #expect(try file.isUpToDate(with: events.reversed(), in: rewritten))
    }

    @Test func missingExtraAndOtherHooksAreOld() throws {
        let connected = try file.connecting(events, in: Data(Self.settings.utf8))
        #expect(try file.isUpToDate(with: events, in: connected))
        #expect(try !file.isUpToDate(with: events.filter { $0 != .interrupt }, in: connected))
        #expect(try !file.isUpToDate(with: events, in: file.connecting([.stop, .sessionStart], in: connected)))
        #expect(try !file.isUpToDate(with: events, in: Data(Self.settings.utf8)))

        let text = String(decoding: connected, as: UTF8.self)
        for (part, other) in [
            ("Stop; exit 0", "Stop"), ("\"async\": true", "\"async\": false"), ("\"timeout\": 1\n", "\"timeout\": 60\n"),
            ("\"PreToolUse\": [", "\"FutureEvent\": ["),
        ] {
            let place = try #require(text.range(of: part), "\(part) is not there")
            #expect(try !file.isUpToDate(with: events, in: Data(text.replacingCharacters(in: place, with: other).utf8)), "\(other)")
        }

        // Hears about one tool only, or tells everything twice
        var settings = try #require(try json(connected) as? [String: Any])
        let hooks = try #require(settings["hooks"] as? [String: [[String: Any]]])
        var narrow = hooks, double = hooks
        narrow["PreToolUse"]?[0]["matcher"] = "Bash"
        double["PreToolUse"]? += hooks["PreToolUse"] ?? []
        for other in [narrow, double] {
            settings["hooks"] = other
            #expect(try !file.isUpToDate(with: events, in: JSONSerialization.data(withJSONObject: settings)))
        }
    }

    @Test func ourHookLeavesAGroupThatSomebodyElseShares() throws {
        let command = file.command(for: .stop).replacingOccurrences(of: "\"", with: "\\\"")
        let mixed = #"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"\#(command)"},{"type":"command","command":"say done"}]}]}}"#
        let after = try file.disconnecting(Data(mixed.utf8))
        #expect(String(decoding: after, as: UTF8.self) == #"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"say done"}]}]}}"#)
    }

    @Test func theHooksUnderTheOldNameAreReplaced() throws {
        let old = HookFile(helper: "Library/Application Support/Brovko/bin/brovko-hook")
        let new = HookFile(helper: file.helper, oldHelper: old.helper)
        let before = try old.connecting([.stop], in: Data("{}".utf8))
        #expect(try new.connectedEvents(in: before) == [.stop])
        #expect(try !new.isUpToDate(with: [.stop], in: before))
        let after = try new.connecting([.stop], in: before)
        #expect(try new.isUpToDate(with: [.stop], in: after))
        #expect(try old.connectedEvents(in: after).isEmpty)
        #expect(try new.disconnecting(before) == new.disconnecting(after))
    }

    @Test func aTestCopyDoesNotTakeTheHooksOfTheRealOne() throws {
        let other = HookFile(helper: "Library/Application Support/LiveNotchTest/bin/livenotch-hook")
        let both = try other.connecting([.stop], in: file.connecting([.stop], in: Data("{}".utf8)))
        #expect(try file.connectedEvents(in: other.disconnecting(both)) == [.stop])
        #expect(try other.connectedEvents(in: file.disconnecting(both)) == [.stop])
    }

    @Test(arguments: [
        "", "not json", "[]", "{", #"{"a":1,}"#, "{ // note\n}", #"{"hooks":[]}"#, #"{"hooks":{"Stop":{}}}"#, #"{"hooks":{},"hooks":{}}"#,
        #"{"hooks":{"Stop":[],"Stop":[]}}"#, #"{"a":01}"#, "{} {}",
    ])
    func aFileThatIsNotUnderstoodIsNeverChanged(text: String) {
        #expect(throws: HookFile.Trouble.self) { try file.connecting(events, in: Data(text.utf8)) }
    }

    @Test func theNewPartLooksLikeTheRestOfTheFile() throws {
        let tabs = try file.connecting([.stop], in: Data("{\n\t\"model\": \"opus\"\n}\n".utf8))
        #expect(String(decoding: tabs, as: UTF8.self) == """
        {
        \t"model": "opus",
        \t"hooks": {
        \t\t"Stop": [
        \t\t\t{
        \t\t\t\t"hooks": [
        \t\t\t\t\t{
        \t\t\t\t\t\t"type": "command",
        \t\t\t\t\t\t"command": "h=\\"$HOME/Library/Application Support/LiveNotch/bin/livenotch-hook\\"; [ -x \\"$h\\" ] && \\"$h\\" Stop; exit 0",
        \t\t\t\t\t\t"async": true
        \t\t\t\t\t}
        \t\t\t\t]
        \t\t\t}
        \t\t]
        \t}
        }

        """)
    }

    @Test func goodbyeAndEscAreNotSentInTheBackground() throws {
        let hooks = try #require(try json(Data(file.preview(of: events).utf8))["hooks"] as? [String: [[String: [[String: Any]]]]])
        for event in events {
            let handler = try #require(hooks[event.rawValue]?.first?["hooks"]?.first)
            #expect((handler["async"] as? Bool == true) == (event != .sessionEnd && event != .interrupt))
            #expect((handler["timeout"] as? Int == 1) == (event == .sessionEnd || event == .interrupt))
        }
    }

    @Test(arguments: [(#"{"disableAllHooks":true}"#, true), (#"{"allowManagedHooksOnly":true}"#, true), (#"{"disableAllHooks":false}"#, false), ("x", false)])
    func noticesThatHooksAreTurnedOff(text: String, isOff: Bool) {
        #expect(HookFile.hasHooksTurnedOff(in: Data(text.utf8)) == isOff)
    }
}

private extension Substring {
    func trimmingSuffix(_ suffix: String) -> String { hasSuffix(suffix) ? String(dropLast(suffix.count)) : String(self) }
}
