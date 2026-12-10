import Foundation
import Testing
@testable import QuotaBarCore

struct CodexRateLimitsParserTests {
    let now = Date(timeIntervalSince1970: 5)
    // Réponse réelle capturée le 2026-12-10 (champs utiles)
    let response = #"{"id":1,"result":{"ordinaryUsageAllowed":true,"rateLimits":{"limitId":"codex","limitName":null,"primary":{"usedPercent":84,"windowDurationMins":300,"resetsAt":1796920443},"secondary":{"usedPercent":13,"windowDurationMins":10080,"resetsAt":1797347747},"credits":{"hasCredits":false},"planType":"plus"}}}"#

    func quota(_ line: String) -> ProviderQuota? {
        if case .rateLimits(let q) = CodexRateLimitsParser.parseLine(Data(line.utf8), now: now) { return q }
        return nil
    }

    @Test func parsesReadResponse() {
        let q = quota(response)
        #expect(q?.fiveHour == QuotaWindow(usedPercent: 84, resetsAt: Date(timeIntervalSince1970: 1796920443)))
        #expect(q?.weekly == QuotaWindow(usedPercent: 13, resetsAt: Date(timeIntervalSince1970: 1797347747)))
        #expect(q?.plan == "plus")
        #expect(q?.updatedAt == now)
        #expect(q?.error == nil)
    }

    @Test func parsesUpdatedNotification() {
        let line = #"{"method":"account/rateLimits/updated","params":{"rateLimits":{"primary":{"usedPercent":0,"windowDurationMins":300,"resetsAt":10},"secondary":{"usedPercent":1,"windowDurationMins":10080,"resetsAt":20},"planType":"pro"}}}"#
        let q = quota(line)
        #expect(q?.fiveHour?.usedPercent == 0)
        #expect(q?.weekly?.usedPercent == 1)
        #expect(q?.plan == "pro")
    }

    @Test func windowsIdentifiedByDuration() {
        let line = #"{"id":3,"result":{"rateLimits":{"primary":{"usedPercent":50,"windowDurationMins":10080,"resetsAt":1},"secondary":{"usedPercent":7,"windowDurationMins":300,"resetsAt":2}}}}"#
        let q = quota(line)
        #expect(q?.fiveHour?.usedPercent == 7)
        #expect(q?.weekly?.usedPercent == 50)
    }

    @Test func missingDurationFallsBackToPosition() {
        let line = #"{"id":3,"result":{"rateLimits":{"primary":{"usedPercent":9},"secondary":{"usedPercent":4}}}}"#
        let q = quota(line)
        #expect(q?.fiveHour == QuotaWindow(usedPercent: 9, resetsAt: nil))
        #expect(q?.weekly == QuotaWindow(usedPercent: 4, resetsAt: nil))
    }

    @Test func nullSecondaryIsNil() {
        let line = #"{"id":2,"result":{"rateLimits":{"primary":{"usedPercent":12,"windowDurationMins":300,"resetsAt":1},"secondary":null}}}"#
        let q = quota(line)
        #expect(q?.fiveHour?.usedPercent == 12)
        #expect(q?.weekly == nil)
    }

    @Test func errorResponse() {
        let line = #"{"id":1,"error":{"code":-32600,"message":"not logged in"}}"#
        #expect(CodexRateLimitsParser.parseLine(Data(line.utf8), now: now) == .error(id: 1, message: "not logged in"))
    }

    @Test func unrelatedMessageIsOther() {
        #expect(CodexRateLimitsParser.parseLine(Data(#"{"id":0,"result":{"userAgent":"x"}}"#.utf8), now: now) == .other)
        #expect(CodexRateLimitsParser.parseLine(Data("garbage".utf8), now: now) == .other)
    }
}
