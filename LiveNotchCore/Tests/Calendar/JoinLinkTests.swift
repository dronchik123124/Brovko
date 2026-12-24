import Foundation
import Testing
@testable import LiveNotchCore

struct JoinLinkTests {
    @Test(arguments: [
        "https://zoom.us/j/123456789?pwd=abc",
        "https://us02web.zoom.us/j/123456789",
        "https://meet.google.com/abc-defg-hij",
        "https://teams.microsoft.com/l/meetup-join/19%3ameeting_abc/0?context=1",
        "https://teams.live.com/meet/9312345678",
        "https://example.webex.com/meet/someone",
        "https://example.webex.com/example/j.php?MTID=m123",
        "https://facetime.apple.com/join#v=1&p=abc",
        "https://app.slack.com/huddle/T123/C456",
        "https://meet.jit.si/LiveNotchTest"
    ])
    func knowsACall(_ link: String) { #expect(JoinLink.find(in: ["Agenda\n\(link)\nSee you"]) == URL(string: link)) }

    @Test(arguments: [
        "https://zoom.us/u/abc", "https://support.zoom.us/hc/en-us", "https://meet.google.com/", "http://zoom.us/j/123456789",
        "https://zoom.us.example.com/j/123456789", "https://notzoom.us/j/123456789", "https://zoom.us@example.com/j/1",
        "https://example.com/?next=https://zoom.us/j/1", "zoommtg://zoom.us/join?confno=1", "Room 4",
        "https://example.webex.com/example/globalcallin.php?MTID=m123", "https://example.com/example/j.php?MTID=m123"
    ])
    func ignoresEverythingElse(_ text: String) { #expect(JoinLink.find(in: [text]) == nil) }

    @Test func looksInTheGivenOrder() {
        let link = JoinLink.find(in: [nil, "Room 4, https://meet.google.com/abc-defg-hij", "https://zoom.us/j/1"])
        #expect(link?.host() == "meet.google.com")
    }
}
