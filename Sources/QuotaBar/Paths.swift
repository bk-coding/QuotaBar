import Foundation
import QuotaBarCore

enum Paths {
    static let home = FileManager.default.homeDirectoryForCurrentUser
    static let supportDir = home.appendingPathComponent("Library/Application Support/QuotaBar")
    static let claudeSnapshot = supportDir.appendingPathComponent("claude.json")
    static let statusLineScript = supportDir.appendingPathComponent("quotabar-statusline")
    /// Commande de status line d'origine de l'utilisateur, rappelée pour l'affichage du terminal.
    static let displayCommand = supportDir.appendingPathComponent("display-command")
    static let claudeSettings = home.appendingPathComponent(".claude/settings.json")

    /// Recherché à chaque lancement de Codex : la CLI peut être installée ou déplacée entre-temps.
    static func codexBinary() -> URL? {
        CodexLocator.find(environment: ProcessInfo.processInfo.environment, home: home,
                          isExecutable: { FileManager.default.isExecutableFile(atPath: $0) })
    }
}
