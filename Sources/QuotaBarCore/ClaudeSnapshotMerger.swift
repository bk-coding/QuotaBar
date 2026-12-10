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
        // Une capture qui apporte ou confirme des chiffres avance l'heure de mise à jour, jusqu'à
        // l'heure où sa session les a obtenus (jamais en arrière).
        let refreshed = five.fromIncoming || week.fromIncoming
        let updatedAt = refreshed ? latest(current.updatedAt, incoming.updatedAt) : current.updatedAt
        return ProviderQuota(fiveHour: five.window, weekly: week.window,
                             updatedAt: updatedAt,
                             plan: incoming.plan ?? current.plan)
    }

    private static func latest(_ a: Date?, _ b: Date?) -> Date? {
        switch (a, b) {
        case let (a?, b?): max(a, b)
        default: a ?? b
        }
    }

    private static func pick(_ current: QuotaWindow?, _ incoming: QuotaWindow?) -> (window: QuotaWindow?, fromIncoming: Bool) {
        guard let incoming else { return (current, false) }
        guard let current else { return (incoming, true) }
        if let c = current.resetsAt, let i = incoming.resetsAt {
            if i > c { return (incoming, true) }
            if i < c { return (current, false) }
            if incoming.usedPercent > current.usedPercent { return (incoming, true) }
            // Même valeur : la capture confirme le chiffre.
            return (current, incoming.usedPercent == current.usedPercent)
        }
        return (incoming, true)
    }
}
