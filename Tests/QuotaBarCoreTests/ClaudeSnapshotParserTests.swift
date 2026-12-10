import Foundation
import Testing
@testable import QuotaBarCore

struct ClaudeSnapshotParserTests {
    let captured = Date(timeIntervalSince1970: 100)

    @Test func parsesBothWindowsEpoch() {
        let json = #"{"rate_limits":{"five_hour":{"used_percentage":72.4,"resets_at":1796920443},"seven_day":{"used_percentage":18,"resets_at":1797347747}}}"#
        let q = ClaudeSnapshotParser.parse(Data(json.utf8), capturedAt: captured)
        #expect(q.fiveHour == QuotaWindow(usedPercent: 72.4, resetsAt: Date(timeIntervalSince1970: 1796920443)))
        #expect(q.weekly == QuotaWindow(usedPercent: 18, resetsAt: Date(timeIntervalSince1970: 1797347747)))
        #expect(q.updatedAt == captured)
        #expect(q.error == nil)
    }

    @Test func acceptsISODate() {
        let json = #"{"rate_limits":{"five_hour":{"used_percentage":5,"resets_at":"2026-12-10T14:32:00Z"},"seven_day":{"used_percentage":1,"resets_at":"2026-12-10T14:32:00.500Z"}}}"#
        let q = ClaudeSnapshotParser.parse(Data(json.utf8), capturedAt: captured)
        #expect(q.fiveHour?.resetsAt == Date(timeIntervalSince1970: 1796913120))
        #expect(q.weekly?.resetsAt == Date(timeIntervalSince1970: 1796913120.5))
    }

    @Test func missingWindowIsNil() {
        let json = #"{"rate_limits":{"seven_day":{"used_percentage":40,"resets_at":1797347747}}}"#
        let q = ClaudeSnapshotParser.parse(Data(json.utf8), capturedAt: captured)
        #expect(q.fiveHour == nil)
        #expect(q.weekly?.usedPercent == 40)
        #expect(q.error == nil)
    }

    @Test func noRateLimitsGivesError() {
        let q = ClaudeSnapshotParser.parse(Data(#"{"model":{}}"#.utf8), capturedAt: captured)
        #expect(q.fiveHour == nil)
        #expect(q.weekly == nil)
        #expect(q.error == "Aucune donnée de quota")
    }

    @Test func invalidJSONGivesError() {
        let q = ClaudeSnapshotParser.parse(Data("pas du json".utf8), capturedAt: captured)
        #expect(q.error == "Fichier illisible")
    }
}

struct ClaudeSnapshotParserEdgeTests {
    @Test func zeroAndOnePercentAreKept() {
        let json = #"{"rate_limits":{"five_hour":{"used_percentage":0,"resets_at":1},"seven_day":{"used_percentage":1,"resets_at":1}}}"#
        let q = ClaudeSnapshotParser.parse(Data(json.utf8), capturedAt: Date())
        #expect(q.fiveHour?.usedPercent == 0)
        #expect(q.weekly?.usedPercent == 1)
    }
}

struct ClaudeObservationTimeTests {
    @Test func readsTranscriptPath() {
        let json = #"{"transcript_path":"/x/projects/p/abc.jsonl","rate_limits":{}}"#
        #expect(ClaudeSnapshotParser.transcriptPath(Data(json.utf8)) == "/x/projects/p/abc.jsonl")
        #expect(ClaudeSnapshotParser.transcriptPath(Data(#"{"rate_limits":{}}"#.utf8)) == nil)
    }

    @Test func observedAtUsesTranscriptButNeverLaterThanCapture() {
        let capture = Date(timeIntervalSince1970: 2000)
        #expect(ClaudeSnapshotParser.observedAt(captureModified: capture, transcriptModified: Date(timeIntervalSince1970: 1200)) == Date(timeIntervalSince1970: 1200))
        #expect(ClaudeSnapshotParser.observedAt(captureModified: capture, transcriptModified: Date(timeIntervalSince1970: 2500)) == capture)
        #expect(ClaudeSnapshotParser.observedAt(captureModified: capture, transcriptModified: nil) == capture)
    }
}
