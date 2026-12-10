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

    /// Fichier de conversation de la session qui a écrit la capture (champ documenté de la status line).
    public static func transcriptPath(_ data: Data) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let path = root["transcript_path"] as? String, !path.isEmpty else { return nil }
        return path
    }

    /// Moment où les quotas ont été obtenus : la dernière écriture de la conversation de la session
    /// (sa dernière réponse), jamais après l'écriture de la capture. Une session inactive qui réaffiche
    /// sa status line garde ainsi l'âge réel de ses chiffres.
    public static func observedAt(captureModified: Date, transcriptModified: Date?) -> Date {
        guard let transcriptModified else { return captureModified }
        return min(captureModified, transcriptModified)
    }

    private static func window(_ value: Any?) -> QuotaWindow? {
        guard let dict = value as? [String: Any],
              let used = JSONValue.double(dict["used_percentage"]) else { return nil }
        return QuotaWindow(usedPercent: used, resetsAt: JSONValue.date(dict["resets_at"]))
    }
}
