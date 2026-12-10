import Foundation

/// Trouve la CLI Codex. Une app lancée depuis le Finder n'hérite pas du PATH du shell :
/// on essaie donc les emplacements d'installation usuels avant le PATH.
public enum CodexLocator {
    public static let overrideVariable = "QUOTABAR_CODEX_BINARY"

    public static func candidates(environment: [String: String], home: URL) -> [URL] {
        if let override = environment[overrideVariable] {
            return [URL(fileURLWithPath: override)]
        }
        let homePaths = [".local/bin", ".npm-global/bin", ".bun/bin", ".volta/bin"]
            .map { home.appendingPathComponent($0).appendingPathComponent("codex") }
        let systemPaths = ["/opt/homebrew/bin/codex", "/usr/local/bin/codex"].map { URL(fileURLWithPath: $0) }
        let pathEntries = (environment["PATH"] ?? "").split(separator: ":")
            .map { URL(fileURLWithPath: String($0)).appendingPathComponent("codex") }
        return [homePaths[0]] + systemPaths + homePaths.dropFirst() + pathEntries
    }

    public static func find(environment: [String: String], home: URL,
                            isExecutable: (String) -> Bool) -> URL? {
        candidates(environment: environment, home: home).first { isExecutable($0.path) }
    }
}
