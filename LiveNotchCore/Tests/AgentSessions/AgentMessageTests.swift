import Foundation
import Testing
@testable import LiveNotchCore

struct AgentMessageTests {
    private static let secret = "TOP-SECRET"

    private func message(_ json: String, name: String? = nil, environment: [String: String] = [:]) -> AgentMessage? {
        AgentMessage(
            input: Data(json.utf8), name: name, environment: environment, folder: "/home/somebody/Here", home: "/home/somebody", time: 10
        )
    }

    @Test func nothingPrivateGetsThrough() throws {
        let fields = """
        "session_id":"s1","transcript_path":"/home/somebody/\(Self.secret).jsonl","cwd":"/home/somebody/\(Self.secret)/Shop","permission_mode":"default",
        "prompt":"\(Self.secret)","tool_name":"Bash","tool_input":{"command":"\(Self.secret)"},"tool_response":{"stdout":"\(Self.secret)"},"tool_use_id":"t1",
        "message":"\(Self.secret)","title":"\(Self.secret)","last_assistant_message":"\(Self.secret)","error":"\(Self.secret)","error_details":"\(Self.secret)",
        "background_tasks":[{"id":"1","type":"shell","command":"\(Self.secret)","description":"\(Self.secret)"}],"custom_instructions":"\(Self.secret)",
        "reason":"\(Self.secret)","source":"\(Self.secret)","notification_type":"\(Self.secret)"
        """
        for event in HookEvent.allCases {
            let message = try #require(message("{\"hook_event_name\":\"\(event.rawValue)\",\(fields)}"))
            let sent = String(decoding: try JSONEncoder().encode(message), as: UTF8.self)
            // These three are single words in reality, and each is read only for the event that it belongs to
            let words = [HookEvent.notification: "notification", .sessionStart: "source", .sessionEnd: "reason", .interrupt: "reason"]
            #expect(sent.components(separatedBy: Self.secret).count - 1 == (words[event] == nil ? 0 : 1), "\(event)")
            #expect(message.project == "Shop")
            #expect(message.tool == "Bash")
            #expect(message.hasBackgroundTasks)
        }
    }

    @Test func ofAPlanOnlyTheStatesGetThrough() throws {
        let input = """
        {"hook_event_name":"PostToolUse","session_id":"s1","tool_name":"mcp__ccd_turn__update_plan","tool_response":"\(Self.secret)",
        "tool_input":{"intro":"\(Self.secret)","scope":"\(Self.secret)","items":[
        {"content":"\(Self.secret)","status":"completed"},{"content":"\(Self.secret)","status":"in_progress","extra":"\(Self.secret)"}]}}
        """
        let sent = try #require(message(input))
        #expect(sent.plan == .list([.init(state: .completed), .init(state: .current)]))
        #expect(!String(decoding: try JSONEncoder().encode(sent), as: UTF8.self).contains(Self.secret))
        #expect(message(input.replacingOccurrences(of: "\"session_id\"", with: "\"agent_id\":\"x\",\"session_id\""))?.plan == nil)
        #expect(message(input.replacingOccurrences(of: "PostToolUse", with: "PreToolUse"))?.plan == nil)
    }

    @Test func everyPlanToolIsUnderstood() {
        func plan(_ tool: String, _ input: String, _ response: String = "{}") -> AgentPlan.Change? {
            message("{\"hook_event_name\":\"PostToolUse\",\"session_id\":\"s\",\"tool_name\":\"\(tool)\",\"tool_input\":\(input),\"tool_response\":\(response)}")?.plan
        }
        #expect(plan("mcp__ccd_turn__update_plan", #"{"advance":true}"#) == .move(isNext: true, done: [], start: nil))
        #expect(plan("mcp__ccd_turn__update_plan", #"{"done":[2],"start":4}"#) == .move(isNext: false, done: [2], start: 4))
        #expect(plan("TodoWrite", #"{"todos":[{"content":"Build","status":"pending","activeForm":"Building"}]}"#) == .list([.init(state: .pending)]))
        #expect(plan("TaskCreate", #"{"subject":"Build","description":"d"}"#, #"{"task":{"id":"1","subject":"Build"}}"#) == .add(id: "1"))
        #expect(plan("TaskCreate", #"{"subject":"Build"}"#, "\"Task created\"") == nil)
        #expect(plan("TaskUpdate", #"{"taskId":"1","status":"in_progress"}"#) == .update(id: "1", state: .current))
        #expect(plan("TaskUpdate", #"{"taskId":"1","status":"deleted"}"#) == .remove(id: "1"))
        #expect(plan("Bash", #"{"items":[],"advance":true}"#) == nil)
    }

    @Test func aLongPlanStillFitsIntoOneLine() throws {
        let item = "{\"content\":\"\(String(repeating: "ї", count: 300))\",\"status\":\"pending\"}"
        for count in [12, 40, 200] {
            let items = Array(repeating: item, count: count).joined(separator: ",")
            let sent = try #require(message("{\"hook_event_name\":\"PostToolUse\",\"session_id\":\"s\",\"tool_name\":\"TodoWrite\",\"tool_input\":{\"todos\":[\(items)]}}"))
            #expect(try JSONEncoder().encode(sent).count < AgentMessage.sizeLimit, "\(count)")
        }
    }

    @Test func aLongTextStillFitsIntoOneLine() throws {
        let long = String(repeating: "\u{1F436}", count: 5000)
        let message = try #require(message(
            #"{"hook_event_name":"PreToolUse","session_id":"\#(long)","tool_name":"\#(long)","tool_use_id":"\#(long)","agent_id":"\#(long)"}"#
        ))
        #expect(try JSONEncoder().encode(message).count < AgentMessage.sizeLimit)
    }

    @Test func emptyInputFallsBackOnTheEnvironment() throws {
        let environment = ["CLAUDE_CODE_SESSION_ID": "s2", "CLAUDE_PID": "4242", "TERM_PROGRAM": "ghostty", "__CFBundleIdentifier": "com.mitchellh.ghostty"]
        let message = try #require(message("", name: "Stop", environment: environment))
        #expect(message.event == .stop)
        #expect(message.session == "s2")
        #expect(message.process == 4242)
        #expect(message.project == "Here")
        #expect(message.terminal == "ghostty")
        #expect(self.message("", name: "Stop") == nil)
        #expect(self.message("", name: "NewThing", environment: environment) == nil)
    }

    @Test func theProjectFolderBeatsTheCurrentOne() {
        let json = #"{"hook_event_name":"Stop","session_id":"s","cwd":"/home/somebody/Shop/Sources"}"#
        #expect(message(json)?.project == "Sources")
        #expect(message(json, environment: ["CLAUDE_PROJECT_DIR": "/home/somebody/Shop"])?.project == "Shop")
        #expect(message(json, environment: ["CLAUDE_PROJECT_DIR": "/home/somebody/"])?.project == "~")
    }

    @Test func aFieldOfAnotherKindDoesNotSpoilTheRest() {
        let message = message(#"{"hook_event_name":"PreToolUse","session_id":"s","tool_name":["Bash"],"agent_id":7,"background_tasks":"none"}"#)
        #expect(message?.session == "s")
        #expect(message?.tool == nil)
        #expect(message?.agent == nil)
        #expect(message?.hasBackgroundTasks == false)
    }

    @Test func onlyKnownErrorsAreNamed() {
        #expect(message(#"{"hook_event_name":"StopFailure","session_id":"s","error":"rate_limit"}"#)?.failure == .rateLimit)
        #expect(message(#"{"hook_event_name":"StopFailure","session_id":"s","error":"something new"}"#)?.failure == .unknown)
        #expect(message(#"{"hook_event_name":"PostToolUseFailure","session_id":"s","error":"rate_limit"}"#)?.failure == nil)
    }

    @Test func theAppReadsWhatTheHelperWrites() throws {
        let sent = try #require(message(#"{"hook_event_name":"SubagentStart","session_id":"s","agent_id":"a","agent_type":"Explore"}"#))
        #expect(try JSONDecoder().decode(AgentMessage.self, from: JSONEncoder().encode(sent)) == sent)
    }
}
