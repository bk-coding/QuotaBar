import Foundation

/// Supprime les fichiers temporaires laissés par un script de status line tué brutalement.
public enum TempFileJanitor {
    static let prefixes = [".stdin.", ".claude.json."]

    @discardableResult
    public static func removeStale(in dir: URL, olderThan age: TimeInterval, now: Date) -> Int {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: dir.path) else { return 0 }
        var removed = 0
        for name in names where prefixes.contains(where: { name.hasPrefix($0) }) {
            let url = dir.appendingPathComponent(name)
            guard let modified = (try? fm.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date,
                  now.timeIntervalSince(modified) > age else { continue }
            if (try? fm.removeItem(at: url)) != nil { removed += 1 }
        }
        return removed
    }
}
