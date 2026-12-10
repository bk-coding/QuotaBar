import Foundation

/// Lit le JSON que Claude Code passe à la status line (capturé dans claude.json).
public enum ClaudeSnapshotParser {
    public static func parse(_ data: Data, capturedAt: Date) -> ProviderQuota {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return ProviderQuota(error: "Fichier illisible")
        }
        guard let limits = root["rate_limits"] as? [String: Any] else {
            return ProviderQuota(error: "Aucune donnée de quota")
        }
        return ProviderQuota(fiveHour: window(limits["five_hour"]),
                             weekly: window(limits["seven_day"]),
                             updatedAt: capturedAt)
    }

    private static func window(_ value: Any?) -> QuotaWindow? {
        guard let dict = value as? [String: Any],
              let used = JSONValue.double(dict["used_percentage"]) else { return nil }
        return QuotaWindow(usedPercent: used, resetsAt: JSONValue.date(dict["resets_at"]))
    }
}
