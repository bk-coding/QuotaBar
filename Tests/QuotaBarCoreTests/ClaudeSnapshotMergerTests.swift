import Foundation
import Testing
@testable import QuotaBarCore

struct ClaudeSnapshotMergerTests {
    let r1 = Date(timeIntervalSince1970: 1796916000)
    let r2 = Date(timeIntervalSince1970: 1796916000 + 5 * 3600)
    let t0 = Date(timeIntervalSince1970: 1000)
    let t1 = Date(timeIntervalSince1970: 2000)

    func q(_ five: Double?, _ fiveReset: Date?, week: Double? = 18, at: Date) -> ProviderQuota {
        ProviderQuota(fiveHour: five.map { QuotaWindow(usedPercent: $0, resetsAt: fiveReset) },
                      weekly: week.map { QuotaWindow(usedPercent: $0, resetsAt: r2) }, updatedAt: at)
    }

    let tOld = Date(timeIntervalSince1970: 500)

    @Test func staleSessionCannotLowerSameWindow() {
        // Session active à 76 %, puis une session inactive (dernière réponse plus ancienne) réécrit 40 %
        let merged = ClaudeSnapshotMerger.merge(current: q(76, r1, at: t0), incoming: q(40, r1, at: tOld))
        #expect(merged.fiveHour?.usedPercent == 76)
        #expect(merged.updatedAt == t0)
    }

    @Test func sameValueFromActiveSessionRefreshesTime() {
        // Utilisation stable à 80 % : une nouvelle réponse confirme le chiffre, l'heure doit avancer
        let merged = ClaudeSnapshotMerger.merge(current: q(80, r1, week: 19, at: t0), incoming: q(80, r1, week: 19, at: t1))
        #expect(merged.fiveHour?.usedPercent == 80)
        #expect(merged.updatedAt == t1)
    }

    @Test func sameValueFromIdleSessionKeepsTime() {
        let merged = ClaudeSnapshotMerger.merge(current: q(80, r1, week: 19, at: t0), incoming: q(80, r1, week: 19, at: tOld))
        #expect(merged.updatedAt == t0)
    }

    @Test func higherUsageInSameWindowWins() {
        let merged = ClaudeSnapshotMerger.merge(current: q(76, r1, at: t0), incoming: q(80, r1, at: t1))
        #expect(merged.fiveHour?.usedPercent == 80)
        #expect(merged.updatedAt == t1)
    }

    @Test func newerWindowWinsEvenIfLower() {
        let merged = ClaudeSnapshotMerger.merge(current: q(76, r1, at: t0), incoming: q(3, r2, at: t1))
        #expect(merged.fiveHour == QuotaWindow(usedPercent: 3, resetsAt: r2))
    }

    @Test func olderWindowIsIgnored() {
        let merged = ClaudeSnapshotMerger.merge(current: q(3, r2, at: t0), incoming: q(90, r1, at: t1))
        #expect(merged.fiveHour == QuotaWindow(usedPercent: 3, resetsAt: r2))
    }

    @Test func emptySnapshotKeepsCurrent() {
        let current = q(76, r1, at: t0)
        let empty = ProviderQuota(updatedAt: t1)
        #expect(ClaudeSnapshotMerger.merge(current: current, incoming: empty) == current)
        let err = ProviderQuota(error: "Aucune donnée de quota")
        #expect(ClaudeSnapshotMerger.merge(current: current, incoming: err) == current)
    }

    @Test func missingWindowKeepsCurrentWindow() {
        let merged = ClaudeSnapshotMerger.merge(current: q(76, r1, at: t0), incoming: q(nil, nil, week: 20, at: t1))
        #expect(merged.fiveHour?.usedPercent == 76)
        #expect(merged.weekly?.usedPercent == 20)
        #expect(merged.updatedAt == t1)
    }

    @Test func firstSnapshotIsTakenAsIs() {
        let err = ProviderQuota(error: "En attente d’une réponse de Claude Code")
        let incoming = q(10, r1, at: t1)
        #expect(ClaudeSnapshotMerger.merge(current: err, incoming: incoming) == incoming)
        let bad = ProviderQuota(error: "Fichier illisible")
        #expect(ClaudeSnapshotMerger.merge(current: .empty, incoming: bad) == bad)
    }
}
