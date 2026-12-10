import Foundation

/// Une fenêtre de quota (5 h ou semaine).
public struct QuotaWindow: Equatable, Sendable {
    public var usedPercent: Double
    public var resetsAt: Date?

    public init(usedPercent: Double, resetsAt: Date?) {
        self.usedPercent = usedPercent
        self.resetsAt = resetsAt
    }
}

/// État des quotas d'un outil (Claude Code ou Codex).
public struct ProviderQuota: Equatable, Sendable {
    public var fiveHour: QuotaWindow?
    public var weekly: QuotaWindow?
    public var updatedAt: Date?
    public var plan: String?
    public var error: String?

    public init(fiveHour: QuotaWindow? = nil, weekly: QuotaWindow? = nil, updatedAt: Date? = nil,
                plan: String? = nil, error: String? = nil) {
        self.fiveHour = fiveHour
        self.weekly = weekly
        self.updatedAt = updatedAt
        self.plan = plan
        self.error = error
    }

    public static let empty = ProviderQuota()
}

enum JSONValue {
    static func double(_ value: Any?) -> Double? {
        var result: Double?
        if let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { result = n.doubleValue }
        if let s = value as? String { result = Double(s) }
        guard let result, result.isFinite else { return nil }
        return result
    }

    static func date(_ value: Any?) -> Date? {
        if let s = value as? String {
            let plain = ISO8601DateFormatter()
            if let d = plain.date(from: s) { return d }
            let frac = ISO8601DateFormatter()
            frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return frac.date(from: s)
        }
        if let seconds = double(value) { return Date(timeIntervalSince1970: seconds) }
        return nil
    }
}
