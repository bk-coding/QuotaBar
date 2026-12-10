import Foundation

/// Fusionne une nouvelle capture de status line avec l'état courant.
///
/// Plusieurs sessions Claude Code écrivent le même fichier, et une session inactive peut
/// réécrire des chiffres anciens (sa dernière réponse date d'il y a longtemps). Dans une même
/// fenêtre, l'utilisation ne fait que monter : on garde donc le maximum, une fenêtre plus récente
/// (reset plus tardif) l'emporte toujours, une fenêtre plus ancienne est ignorée, et une capture
/// sans fenêtre ne remplace jamais des chiffres connus.
public enum ClaudeSnapshotMerger {
    public static func merge(current: ProviderQuota, incoming: ProviderQuota) -> ProviderQuota {
        let currentHasData = current.fiveHour != nil || current.weekly != nil
        let incomingHasData = incoming.fiveHour != nil || incoming.weekly != nil
        guard currentHasData else { return incoming }
        guard incomingHasData else { return current }

        let five = pick(current.fiveHour, incoming.fiveHour)
        let week = pick(current.weekly, incoming.weekly)
        let refreshed = five.fromIncoming || week.fromIncoming
        return ProviderQuota(fiveHour: five.window, weekly: week.window,
                             updatedAt: refreshed ? incoming.updatedAt : current.updatedAt,
                             plan: incoming.plan ?? current.plan)
    }

    private static func pick(_ current: QuotaWindow?, _ incoming: QuotaWindow?) -> (window: QuotaWindow?, fromIncoming: Bool) {
        guard let incoming else { return (current, false) }
        guard let current else { return (incoming, true) }
        if let c = current.resetsAt, let i = incoming.resetsAt {
            if i > c { return (incoming, true) }
            if i < c { return (current, false) }
            return incoming.usedPercent > current.usedPercent ? (incoming, true) : (current, false)
        }
        return (incoming, true)
    }
}
