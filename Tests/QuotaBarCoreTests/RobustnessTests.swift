import Foundation
import Testing
@testable import QuotaBarCore

struct NonFiniteTests {
    @Test func nonFiniteStringsAreRejected() {
        let json = #"{"rate_limits":{"five_hour":{"used_percentage":"nan","resets_at":1},"seven_day":{"used_percentage":"inf","resets_at":1}}}"#
        let q = ClaudeSnapshotParser.parse(Data(json.utf8), capturedAt: Date())
        #expect(q.fiveHour == nil)
        #expect(q.weekly == nil)
    }

    @Test func hugeValueDoesNotCrashDisplay() {
        let now = Date(timeIntervalSince1970: 0)
        let w = QuotaWindow(usedPercent: 1e300, resetsAt: now.addingTimeInterval(600))
        #expect(QuotaDisplay.window(w, updatedAt: now, now: now).percentText == "999")
        let neg = QuotaWindow(usedPercent: -5, resetsAt: now.addingTimeInterval(600))
        #expect(QuotaDisplay.window(neg, updatedAt: now, now: now).percentText == "0")
    }
}

struct LineBufferTests {
    @Test func splitsCompleteLinesAndKeepsPartial() {
        var buffer = LineBuffer()
        #expect(buffer.append(Data("{\"a\":1}\n{\"b\"".utf8)) == [Data("{\"a\":1}".utf8)])
        #expect(buffer.append(Data(":2}\n\n".utf8)) == [Data("{\"b\":2}".utf8)])
        #expect(buffer.append(Data("x".utf8)) == [])
        buffer.reset()
        #expect(buffer.append(Data("y\n".utf8)) == [Data("y".utf8)])
    }
}

struct RestartBackoffTests {
    @Test func delaysGrowAndCap() {
        var b = RestartBackoff()
        #expect([b.nextDelay(), b.nextDelay(), b.nextDelay(), b.nextDelay()] == [5, 30, 120, 120])
    }

    @Test func resetsOnlyAfterStableUptime() {
        var b = RestartBackoff()
        _ = b.nextDelay(); _ = b.nextDelay()
        b.processExited(uptime: 10)   // crash juste après une réponse : pas de remise à zéro
        #expect(b.nextDelay() == 120)
        b.processExited(uptime: 61)
        #expect(b.nextDelay() == 5)
    }
}

struct PollWatchdogTests {
    @Test func restartsAfterTwoUnansweredPolls() {
        var w = PollWatchdog()
        #expect(w.willPoll() == false)
        #expect(w.willPoll() == false)
        #expect(w.willPoll() == true)
    }

    @Test func answerResetsCounter() {
        var w = PollWatchdog()
        _ = w.willPoll(); _ = w.willPoll()
        w.didReceiveAnswer()
        #expect(w.willPoll() == false)
    }
}
