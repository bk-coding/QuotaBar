import Foundation

/// Lit et modifie le réglage `statusLine` de ~/.claude/settings.json.
public enum StatusLineConfig {
    public static func isInstalled(settingsData: Data, scriptPath: String) -> Bool {
        guard let root = (try? JSONSerialization.jsonObject(with: settingsData)) as? [String: Any],
              let statusLine = root["statusLine"] as? [String: Any],
              let command = statusLine["command"] as? String else { return false }
        return command.contains(scriptPath)
    }

    public static func installing(settingsData: Data, scriptPath: String) throws -> Data {
        var root: [String: Any] = [:]
        if !settingsData.isEmpty {
            guard let parsed = try JSONSerialization.jsonObject(with: settingsData) as? [String: Any] else {
                throw CocoaError(.fileReadCorruptFile)
            }
            root = parsed
        }
        root["statusLine"] = ["type": "command", "command": "\"\(scriptPath)\""]
        return try JSONSerialization.data(withJSONObject: root,
                                          options: [.prettyPrinted, .withoutEscapingSlashes, .sortedKeys])
    }

    /// Commande de status line en place, si ce n'est pas déjà celle de QuotaBar.
    public static func previousCommand(settingsData: Data, scriptPath: String) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: settingsData)) as? [String: Any],
              let statusLine = root["statusLine"] as? [String: Any],
              let command = statusLine["command"] as? String,
              !command.isEmpty, !command.contains(scriptPath) else { return nil }
        return command
    }

    /// Branche la status line QuotaBar. La commande d'affichage déjà en place est conservée dans
    /// `displayCommandURL` : le script QuotaBar continue de l'appeler pour le terminal.
    public static func repair(settingsURL: URL, scriptPath: String, displayCommandURL: URL, now: Date) throws {
        let fm = FileManager.default
        // Un settings.json en lien symbolique (dotfiles) reste un lien : on écrit sa cible.
        let settingsURL = settingsURL.resolvingSymlinksInPath()
        let original = fm.fileExists(atPath: settingsURL.path) ? try Data(contentsOf: settingsURL) : Data()
        if let previous = previousCommand(settingsData: original, scriptPath: scriptPath) {
            try Data(previous.utf8).write(to: displayCommandURL, options: .atomic)
        }
        if !original.isEmpty {
            let stamp = DateFormatter()
            stamp.locale = Locale(identifier: "en_US_POSIX")
            stamp.dateFormat = "yyyyMMdd-HHmmss"
            let backup = settingsURL.deletingLastPathComponent()
                .appendingPathComponent("settings.json.bak-quotabar-\(stamp.string(from: now))")
            try original.write(to: backup)
            if let mode = try fm.attributesOfItem(atPath: settingsURL.path)[.posixPermissions] {
                try fm.setAttributes([.posixPermissions: mode], ofItemAtPath: backup.path)
            }
        }
        try installing(settingsData: original, scriptPath: scriptPath).write(to: settingsURL, options: .atomic)
    }
}
