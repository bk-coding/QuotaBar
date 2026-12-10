import Foundation

/// Message reçu de `codex app-server` (une ligne JSON).
public enum CodexMessage: Equatable, Sendable {
    case rateLimits(ProviderQuota)
    case error(id: Int?, message: String)
    case other
}

/// Lit les réponses `account/rateLimits/read` et les notifications `account/rateLimits/updated`.
public enum CodexRateLimitsParser {
    public static func parseLine(_ line: Data, now: Date) -> CodexMessage {
        guard let root = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { return .other }

        if let err = root["error"] as? [String: Any] {
            let id = (root["id"] as? NSNumber)?.intValue
            return .error(id: id, message: err["message"] as? String ?? "Erreur Codex")
        }

        let container: [String: Any]?
        if root["method"] as? String == "account/rateLimits/updated" {
            container = root["params"] as? [String: Any]
        } else {
            container = root["result"] as? [String: Any]
        }
        guard let snapshot = container?["rateLimits"] as? [String: Any] else { return .other }
        return .rateLimits(quota(from: snapshot, now: now))
    }

    private static let fiveHourMins = 300
    private static let weekMins = 10080

    private static func quota(from snapshot: [String: Any], now: Date) -> ProviderQuota {
        let raw = [snapshot["primary"], snapshot["secondary"]].map { $0 as? [String: Any] }
        var fiveHour: QuotaWindow?
        var weekly: QuotaWindow?
        for (index, dict) in raw.enumerated() {
            guard let dict, let window = window(dict) else { continue }
            switch (dict["windowDurationMins"] as? NSNumber)?.intValue {
            case fiveHourMins: fiveHour = window
            case weekMins: weekly = window
            default:
                if index == 0, fiveHour == nil { fiveHour = window }
                if index == 1, weekly == nil { weekly = window }
            }
        }
        return ProviderQuota(fiveHour: fiveHour, weekly: weekly, updatedAt: now,
                             plan: snapshot["planType"] as? String)
    }

    private static func window(_ dict: [String: Any]) -> QuotaWindow? {
        guard let used = JSONValue.double(dict["usedPercent"]) else { return nil }
        let reset = JSONValue.double(dict["resetsAt"]).map { Date(timeIntervalSince1970: $0) }
        return QuotaWindow(usedPercent: used, resetsAt: reset)
    }
}
