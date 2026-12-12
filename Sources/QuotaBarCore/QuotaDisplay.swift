import Foundation

public enum QuotaLevel: Equatable, Sendable {
    case normal, warning, critical, stale, unavailable
}

public struct WindowDisplay: Equatable, Sendable {
    public var percentText: String
    public var level: QuotaLevel
    public var resetText: String?

    public init(percentText: String, level: QuotaLevel, resetText: String?) {
        self.percentText = percentText
        self.level = level
        self.resetText = resetText
    }
}

public enum QuotaDisplay {
    public static let warningThreshold = 80
    public static let criticalThreshold = 95
    public static let staleAfter: TimeInterval = 1800


    public static func window(_ w: QuotaWindow?, updatedAt: Date?, now: Date,
                              calendar: Calendar = .current, locale: Locale = Locale(identifier: "fr_FR")) -> WindowDisplay {
        guard let w else { return WindowDisplay(percentText: "—", level: .unavailable, resetText: nil) }
        if let reset = w.resetsAt, reset <= now {
            return WindowDisplay(percentText: "0", level: .normal, resetText: nil)
        }
        let rounded = Int(min(max(w.usedPercent, 0), 999).rounded())
        let resetText = w.resetsAt.map { resetText($0, now: now, calendar: calendar, locale: locale) }
        let level: QuotaLevel
        if let updatedAt, now.timeIntervalSince(updatedAt) > staleAfter {
            level = .stale
        } else if rounded >= criticalThreshold {
            level = .critical
        } else if rounded >= warningThreshold {
            level = .warning
        } else {
            level = .normal
        }
        return WindowDisplay(percentText: String(rounded), level: level, resetText: resetText)
    }

    public static let awaitingTitle = "⏸ Chiffres d’avant la mise en veille"
    public static let awaitingHint = "Envoyez un message dans Claude Code pour les actualiser."

    /// Vrai tant qu'aucune requête Claude Code n'a rafraîchi les chiffres depuis le dernier réveil du Mac.
    public static func isAwaitingRequest(updatedAt: Date?, lastWake: Date?) -> Bool {
        guard let lastWake else { return false }
        guard let updatedAt else { return true }
        return updatedAt < lastWake
    }

    public static func menuBarSegments(claude: ProviderQuota, codex: ProviderQuota, now: Date,
                                       claudeAwaiting: Bool = false) -> [(text: String, level: QuotaLevel)] {
        var segments: [(text: String, level: QuotaLevel)] = []
        for (symbol, quota, greyed) in [("✳ ", claude, claudeAwaiting), ("  ◎ ", codex, false)] {
            let five = window(quota.fiveHour, updatedAt: quota.updatedAt, now: now)
            let week = window(quota.weekly, updatedAt: quota.updatedAt, now: now)
            segments.append((symbol, greyed ? .stale : .normal))
            segments.append((five.percentText, greyed ? .stale : five.level))
            segments.append(("·", greyed ? .stale : .normal))
            segments.append((week.percentText, greyed ? .stale : week.level))
        }
        return segments
    }

    public static func resetText(_ resetsAt: Date, now: Date, calendar: Calendar = .current,
                                 locale: Locale = Locale(identifier: "fr_FR")) -> String {
        let delta = resetsAt.timeIntervalSince(now)
        if delta < 60 { return "reset dans moins d’1 min" }
        let minutes = Int(delta / 60)
        if minutes < 60 { return "reset dans \(minutes) min" }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        if delta < 86400 {
            formatter.dateFormat = "HH:mm"
            return String(format: "reset dans %d h %02d (%@)", minutes / 60, minutes % 60,
                          formatter.string(from: resetsAt))
        }
        formatter.dateFormat = "EEE HH:mm"
        return "reset " + formatter.string(from: resetsAt)
    }

    public static func updatedText(_ updatedAt: Date?, now: Date) -> String {
        guard let updatedAt else { return "jamais mis à jour" }
        let seconds = max(0, Int(now.timeIntervalSince(updatedAt)))
        if seconds < 60 { return "mis à jour il y a \(seconds) s" }
        if seconds < 3600 { return "mis à jour il y a \(seconds / 60) min" }
        return "mis à jour il y a \(seconds / 3600) h"
    }
}
