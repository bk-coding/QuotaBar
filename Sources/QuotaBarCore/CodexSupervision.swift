import Foundation

/// Découpe un flux d'octets en lignes (JSON-RPC « une ligne par message »).
public struct LineBuffer: Sendable {
    private var pending = Data()

    public init() {}

    public mutating func append(_ data: Data) -> [Data] {
        pending.append(data)
        var lines: [Data] = []
        while let newline = pending.firstIndex(of: 0x0A) {
            let line = Data(pending[pending.startIndex..<newline])
            pending.removeSubrange(pending.startIndex...newline)
            if !line.isEmpty { lines.append(line) }
        }
        return lines
    }

    public mutating func reset() {
        pending.removeAll()
    }
}

/// Délais de relance de `codex app-server` : 5 s, 30 s, puis 120 s. Remis à zéro seulement si
/// le processus est resté en vie au moins `stableUptime` secondes.
public struct RestartBackoff: Sendable {
    public static let delays: [TimeInterval] = [5, 30, 120]
    public static let stableUptime: TimeInterval = 60
    private var index = 0

    public init() {}

    public mutating func nextDelay() -> TimeInterval {
        let delay = Self.delays[min(index, Self.delays.count - 1)]
        index += 1
        return delay
    }

    public mutating func processExited(uptime: TimeInterval) {
        if uptime >= Self.stableUptime { index = 0 }
    }

    public mutating func reset() {
        index = 0
    }

    public mutating func jumpToLongest() {
        index = Self.delays.count - 1
    }
}

/// Détecte un app-server bloqué : après 2 relevés sans réponse, le suivant demande une relance.
public struct PollWatchdog: Sendable {
    public static let maxUnanswered = 2
    private var unanswered = 0

    public init() {}

    /// À appeler avant chaque relevé. Renvoie `true` s'il faut relancer le processus.
    public mutating func willPoll() -> Bool {
        if unanswered >= Self.maxUnanswered { return true }
        unanswered += 1
        return false
    }

    public mutating func didReceiveAnswer() {
        unanswered = 0
    }
}
