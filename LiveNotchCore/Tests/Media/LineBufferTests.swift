import Foundation
import Testing
@testable import LiveNotchCore

struct LineBufferTests {
    var buffer = LineBuffer(limit: 20)

    private mutating func append(_ text: String) -> [LineBuffer.Piece] {
        Data(text.utf8).withUnsafeBytes { buffer.append($0) }
    }

    private func line(_ text: String) -> LineBuffer.Piece { .line(Data(text.utf8)) }

    @Test mutating func aLineMayComeInPieces() {
        #expect(append("one\ntw") == [line("one")])
        #expect(append("o").isEmpty)
        #expect(append("\n\nthree\n") == [line("two"), line(""), line("three")])
    }

    @Test mutating func onlyTheNewlineEndsALine() {
        #expect(append("a\u{2028}b\u{85}c\n") == [line("a\u{2028}b\u{85}c")])
    }

    @Test mutating func aLineThatIsTooLongIsReportedAndTheNextOneIsFine() {
        #expect(append("0123456789").isEmpty)
        #expect(append("01234567890").isEmpty)
        #expect(append("tail\nnext\n") == [.dropped, line("next")])
    }
}
