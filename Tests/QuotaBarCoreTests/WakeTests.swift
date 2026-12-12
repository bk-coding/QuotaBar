import Foundation
import Testing
@testable import QuotaBarCore

struct WakeTests {
    let now = Date(timeIntervalSince1970: 1796904000)

    @Test func awaitingWhenLastUpdateIsBeforeWake() {
        let wake = now.addingTimeInterval(-120)
        #expect(QuotaDisplay.isAwaitingRequest(updatedAt: wake.addingTimeInterval(-1), lastWake: wake))
        #expect(QuotaDisplay.isAwaitingRequest(updatedAt: nil, lastWake: wake))
    }

    @Test func notAwaitingWithoutWakeOrAfterNewRequest() {
        let wake = now.addingTimeInterval(-120)
        #expect(!QuotaDisplay.isAwaitingRequest(updatedAt: now.addingTimeInterval(-7200), lastWake: nil))
        #expect(!QuotaDisplay.isAwaitingRequest(updatedAt: wake.addingTimeInterval(1), lastWake: wake))
    }

    @Test func awaitingGreysTheWholeClaudeBlockOnly() {
        let claude = ProviderQuota(fiveHour: QuotaWindow(usedPercent: 97, resetsAt: now.addingTimeInterval(3600)),
                                   weekly: QuotaWindow(usedPercent: 18, resetsAt: now.addingTimeInterval(86400 * 3)),
                                   updatedAt: now.addingTimeInterval(-60))
        let codex = ProviderQuota(fiveHour: QuotaWindow(usedPercent: 84, resetsAt: now.addingTimeInterval(3600)),
                                  weekly: QuotaWindow(usedPercent: 13, resetsAt: now.addingTimeInterval(86400 * 3)),
                                  updatedAt: now)
        let segs = QuotaDisplay.menuBarSegments(claude: claude, codex: codex, now: now, claudeAwaiting: true)
        #expect(segs.map(\.text).joined() == "✳ 97·18  ◎ 84·13")
        #expect(segs.prefix(4).allSatisfy { $0.level == .stale })
        #expect(segs.first { $0.text == "84" }?.level == .warning)
        let normal = QuotaDisplay.menuBarSegments(claude: claude, codex: codex, now: now)
        #expect(normal.first { $0.text == "97" }?.level == .critical)
    }

    @Test func awaitingMessage() {
        #expect(QuotaDisplay.awaitingTitle == "⏸ Chiffres d’avant la mise en veille")
        #expect(QuotaDisplay.awaitingHint == "Envoyez un message dans Claude Code pour les actualiser.")
    }
}
