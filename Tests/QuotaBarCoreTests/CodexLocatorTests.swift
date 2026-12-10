import Foundation
import Testing
@testable import QuotaBarCore

struct CodexLocatorTests {
    let home = URL(fileURLWithPath: "/Users/someone")

    func find(_ executables: Set<String>, env: [String: String] = [:]) -> String? {
        CodexLocator.find(environment: env, home: home, isExecutable: { executables.contains($0) })?.path
    }

    @Test func envOverrideWins() {
        let env = ["QUOTABAR_CODEX_BINARY": "/custom/codex"]
        #expect(find(["/custom/codex", "/opt/homebrew/bin/codex"], env: env) == "/custom/codex")
        #expect(find(["/opt/homebrew/bin/codex"], env: env) == nil)
    }

    @Test func prefersStandaloneInstallThenHomebrew() {
        #expect(find(["/Users/someone/.local/bin/codex", "/opt/homebrew/bin/codex"]) == "/Users/someone/.local/bin/codex")
        #expect(find(["/opt/homebrew/bin/codex", "/usr/local/bin/codex"]) == "/opt/homebrew/bin/codex")
    }

    @Test func findsNodeManagersInstalls() {
        #expect(find(["/Users/someone/.npm-global/bin/codex"]) == "/Users/someone/.npm-global/bin/codex")
        #expect(find(["/Users/someone/.bun/bin/codex"]) == "/Users/someone/.bun/bin/codex")
    }

    @Test func usesPATHLast() {
        #expect(find(["/some/dir/codex"], env: ["PATH": "/usr/bin:/some/dir"]) == "/some/dir/codex")
    }

    @Test func nilWhenNotInstalled() {
        #expect(find([]) == nil)
    }
}
