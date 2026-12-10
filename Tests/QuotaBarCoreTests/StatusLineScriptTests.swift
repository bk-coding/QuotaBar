import Foundation
import Testing
@testable import QuotaBarCore

struct StatusLineScriptTests {
    let script = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/quotabar-statusline")

    func tempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// `displayCommand` : contenu du fichier display-command (nil = pas de fichier).
    func run(stdin: String, dir: URL, displayCommand: String?) throws -> (out: String, status: Int32) {
        let qb = dir.appendingPathComponent("QuotaBar")
        try FileManager.default.createDirectory(at: qb, withIntermediateDirectories: true)
        if let displayCommand {
            try displayCommand.write(to: qb.appendingPathComponent("display-command"), atomically: true, encoding: .utf8)
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = [script.path]
        p.environment = ["QUOTABAR_DIR": qb.path, "HOME": dir.path, "PATH": "/usr/bin:/bin"]
        let input = Pipe(), output = Pipe()
        p.standardInput = input
        p.standardOutput = output
        try p.run()
        input.fileHandleForWriting.write(Data(stdin.utf8))
        try input.fileHandleForWriting.close()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (String(decoding: data, as: UTF8.self), p.terminationStatus)
    }

    @Test func capturesRateLimitsAndDelegates() throws {
        let dir = try tempDir()
        let payload = #"{"rate_limits":{"five_hour":{"used_percentage":3,"resets_at":1}}}"#
        let r = try run(stdin: payload, dir: dir, displayCommand: "cat >/dev/null; printf hello")
        #expect(r.status == 0)
        #expect(r.out == "hello")
        let saved = try String(contentsOf: dir.appendingPathComponent("QuotaBar/claude.json"), encoding: .utf8)
        #expect(saved == payload)
    }

    @Test func displayReceivesSameStdin() throws {
        let dir = try tempDir()
        let r = try run(stdin: #"{"model":{"display_name":"Opus"}}"#, dir: dir, displayCommand: "cat")
        #expect(r.out == #"{"model":{"display_name":"Opus"}}"#)
    }

    @Test func failingDisplayCommandStillExitsZero() throws {
        let dir = try tempDir()
        let r = try run(stdin: "{}", dir: dir, displayCommand: "exit 3")
        #expect(r.status == 0)
    }

    @Test func keepsPreviousCaptureWhenNoRateLimits() throws {
        let dir = try tempDir()
        let qb = dir.appendingPathComponent("QuotaBar")
        try FileManager.default.createDirectory(at: qb, withIntermediateDirectories: true)
        try "OLD".write(to: qb.appendingPathComponent("claude.json"), atomically: true, encoding: .utf8)
        _ = try run(stdin: #"{"model":{}}"#, dir: dir, displayCommand: nil)
        #expect(try String(contentsOf: qb.appendingPathComponent("claude.json"), encoding: .utf8) == "OLD")
    }

    @Test func silentWithoutDisplayCommand() throws {
        let dir = try tempDir()
        // Même si un ~/.claude/statusline-command.sh existe : plus de délégation implicite
        try FileManager.default.createDirectory(at: dir.appendingPathComponent(".claude"), withIntermediateDirectories: true)
        try "printf implicite".write(to: dir.appendingPathComponent(".claude/statusline-command.sh"), atomically: true, encoding: .utf8)
        let r = try run(stdin: #"{"rate_limits":{}}"#, dir: dir, displayCommand: nil)
        #expect(r.status == 0)
        #expect(r.out == "")
    }
}

struct StatusLineScriptKillTests {
    let script = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/quotabar-statusline")

    @Test func noTempFileLeftWhenTerminated() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = [script.path]
        p.environment = ["QUOTABAR_DIR": dir.path, "HOME": dir.path, "PATH": "/usr/bin:/bin"]
        let input = Pipe()
        p.standardInput = input
        try p.run()
        input.fileHandleForWriting.write(Data(#"{"rate_limits":"#.utf8))   // stdin laissé ouvert : le script attend
        Thread.sleep(forTimeInterval: 0.5)
        p.terminate()
        p.waitUntilExit()
        let left = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        #expect(left.filter { $0.hasPrefix(".") }.isEmpty, "restes : \(left)")
    }
}

struct TempFileJanitorTests {
    @Test func removesOnlyOldScriptTempFiles() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let now = Date()
        func make(_ name: String, age: TimeInterval) throws {
            let url = dir.appendingPathComponent(name)
            try Data("x".utf8).write(to: url)
            try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-age)], ofItemAtPath: url.path)
        }
        try make(".stdin.abc123", age: 7200)          // reste d'un script tué (SIGKILL)
        try make(".claude.json.def456", age: 7200)
        try make(".stdin.recent1", age: 10)           // script peut-être encore en cours
        try make("claude.json", age: 7200)            // la capture elle-même
        try make("quotabar-statusline", age: 7200)
        let removed = TempFileJanitor.removeStale(in: dir, olderThan: 3600, now: now)
        #expect(removed == 2)
        let left = Set(try FileManager.default.contentsOfDirectory(atPath: dir.path))
        #expect(left == [".stdin.recent1", "claude.json", "quotabar-statusline"])
    }
}
