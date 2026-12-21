import Foundation
@testable import Services
import Testing

struct LineBufferTests {
    @Test
    func joinsALineThatArrivesInParts() {
        var buffer = LineBuffer()

        #expect(buffer.append(Data("one".utf8)).isEmpty)
        #expect(buffer.append(Data(" line\ntwo\n\nthr".utf8)) == [Data("one line".utf8), Data("two".utf8)])
        #expect(buffer.append(Data("ee\n".utf8)) == [Data("three".utf8)])
    }
}
