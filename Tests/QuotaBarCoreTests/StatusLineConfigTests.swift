import Foundation
import Testing
@testable import QuotaBarCore

struct StatusLineConfigTests {
    let scriptPath = "/Users/x/Library/Application Support/QuotaBar/quotabar-statusline"
    let original = #"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"a"}]}]},"statusLine":{"type":"command","command":"x"},"model":"opus"}"#

    func object(_ data: Data) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func notInstalledInitially() {
        #expect(StatusLineConfig.isInstalled(settingsData: Data(original.utf8), scriptPath: scriptPath) == false)
    }

    @Test func installPreservesOtherKeys() throws {
        let out = try StatusLineConfig.installing(settingsData: Data(original.utf8), scriptPath: scriptPath)
        let obj = try object(out)
        #expect(StatusLineConfig.isInstalled(settingsData: out, scriptPath: scriptPath))
        #expect(obj["model"] as? String == "opus")
        let before = try object(Data(original.utf8))
        #expect(NSDictionary(dictionary: obj["hooks"] as! [String: Any]) == NSDictionary(dictionary: before["hooks"] as! [String: Any]))
        let sl = obj["statusLine"] as? [String: Any]
        #expect(sl?["type"] as? String == "command")
        #expect(sl?["command"] as? String == "\"\(scriptPath)\"")
    }

    @Test func installOnEmptySettings() throws {
        let out = try StatusLineConfig.installing(settingsData: Data(), scriptPath: scriptPath)
        #expect(StatusLineConfig.isInstalled(settingsData: out, scriptPath: scriptPath))
    }

    @Test func repairWritesBackup() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let settings = dir.appendingPathComponent("settings.json")
        try Data(original.utf8).write(to: settings)
        try StatusLineConfig.repair(settingsURL: settings, scriptPath: scriptPath, displayCommandURL: dir.appendingPathComponent("display-command"), now: Date(timeIntervalSince1970: 0))
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        let backup = try #require(files.first { $0.hasPrefix("settings.json.bak-quotabar-") })
        #expect(try Data(contentsOf: dir.appendingPathComponent(backup)) == Data(original.utf8))
        #expect(StatusLineConfig.isInstalled(settingsData: try Data(contentsOf: settings), scriptPath: scriptPath))
    }
}

struct StatusLineConfigSafetyTests {
    let scriptPath = "/x/QuotaBar/quotabar-statusline"

    func tempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func backupKeepsOriginalPermissions() throws {
        let dir = try tempDir()
        let settings = dir.appendingPathComponent("settings.json")
        try Data("{}".utf8).write(to: settings)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: settings.path)
        try StatusLineConfig.repair(settingsURL: settings, scriptPath: scriptPath, displayCommandURL: dir.appendingPathComponent("display-command"), now: Date(timeIntervalSince1970: 0))
        let backup = try #require(try FileManager.default.contentsOfDirectory(atPath: dir.path).first { $0.contains(".bak-quotabar-") })
        let mode = try FileManager.default.attributesOfItem(atPath: dir.appendingPathComponent(backup).path)[.posixPermissions] as? Int
        #expect(mode == 0o600)
    }

    @Test func symlinkedSettingsStaysSymlink() throws {
        let dir = try tempDir()
        let real = dir.appendingPathComponent("dotfiles-settings.json")
        try Data("{}".utf8).write(to: real)
        let link = dir.appendingPathComponent("settings.json")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        try StatusLineConfig.repair(settingsURL: link, scriptPath: scriptPath, displayCommandURL: dir.appendingPathComponent("display-command"), now: Date(timeIntervalSince1970: 0))
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == real.path)
        #expect(StatusLineConfig.isInstalled(settingsData: try Data(contentsOf: real), scriptPath: scriptPath))
    }
}

struct StatusLineDelegationTests {
    let scriptPath = "/x/QuotaBar/quotabar-statusline"

    func setup(_ settings: String) throws -> (settings: URL, display: URL) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("settings.json")
        try Data(settings.utf8).write(to: url)
        return (url, dir.appendingPathComponent("display-command"))
    }

    @Test func previousCommandIsSavedForDisplay() throws {
        let f = try setup(#"{"statusLine":{"type":"command","command":"npx ccstatusline"}}"#)
        try StatusLineConfig.repair(settingsURL: f.settings, scriptPath: scriptPath,
                                    displayCommandURL: f.display, now: Date(timeIntervalSince1970: 0))
        #expect(try String(contentsOf: f.display, encoding: .utf8) == "npx ccstatusline")
    }

    @Test func ourOwnCommandIsNeverSaved() throws {
        let f = try setup(#"{"statusLine":{"type":"command","command":"\"/x/QuotaBar/quotabar-statusline\""}}"#)
        try Data("bash ~/mine.sh".utf8).write(to: f.display)
        try StatusLineConfig.repair(settingsURL: f.settings, scriptPath: scriptPath,
                                    displayCommandURL: f.display, now: Date(timeIntervalSince1970: 0))
        #expect(try String(contentsOf: f.display, encoding: .utf8) == "bash ~/mine.sh")
    }

    @Test func noPreviousStatusLineWritesNothing() throws {
        let f = try setup(#"{"model":"opus"}"#)
        try StatusLineConfig.repair(settingsURL: f.settings, scriptPath: scriptPath,
                                    displayCommandURL: f.display, now: Date(timeIntervalSince1970: 0))
        #expect(FileManager.default.fileExists(atPath: f.display.path) == false)
    }
}
