import Foundation
import QuotaBarCore

/// Client JSON-RPC de `codex app-server` (interface officielle de la CLI Codex).
@MainActor
final class CodexAppServerClient {
    private let store: QuotaStore
    private var process: Process?
    private var input: FileHandle?
    private var lines = LineBuffer()
    private var backoff = RestartBackoff()
    private var watchdog = PollWatchdog()
    private var startedAt = Date()
    private var nextId = 1
    private var pollTimer: Timer?
    private var generation = 0
    private var stopping = false
    private var restartPending = false

    private static let pollInterval: TimeInterval = 60

    init(store: QuotaStore) {
        self.store = store
    }

    func start() {
        stopping = false
        guard let binary = Paths.codexBinary() else {
            store.codex.error = "CLI Codex introuvable (installez-la puis connectez-vous)"
            // Le binaire peut manquer un instant (mise à jour de Codex) : on réessaie plus tard.
            backoff.jumpToLongest()
            scheduleRestart()
            return
        }
        generation += 1
        let gen = generation
        lines.reset()
        watchdog = PollWatchdog()

        let p = Process()
        p.executableURL = binary
        p.arguments = ["app-server"]
        var env = ProcessInfo.processInfo.environment
        // Une CLI installée via npm a besoin de trouver `node` à côté d'elle.
        let extra = [binary.deletingLastPathComponent().path, "\(Paths.home.path)/.local/bin",
                     "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"].joined(separator: ":")
        env["PATH"] = env["PATH"].map { "\(extra):\($0)" } ?? extra
        p.environment = env
        let stdinPipe = Pipe(), stdoutPipe = Pipe()
        p.standardInput = stdinPipe
        p.standardOutput = stdoutPipe
        p.standardError = FileHandle.nullDevice

        stdoutPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.receive(data, generation: gen) }
            }
        }
        p.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.handleExit(generation: gen) }
            }
        }

        do {
            try p.run()
        } catch {
            store.codex.error = "Impossible de lancer codex : \(error.localizedDescription)"
            scheduleRestart()
            return
        }
        process = p
        input = stdinPipe.fileHandleForWriting
        startedAt = Date()

        send(["id": 0, "method": "initialize",
              "params": ["clientInfo": ["name": "quotabar", "version": "1.0"]]])
        send(["method": "initialized"])
        refresh()
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func refresh() {
        guard process?.isRunning == true else {
            if process == nil, !stopping {
                backoff.reset()
                start()
            }
            return
        }
        if watchdog.willPoll() {
            // Aucune réponse aux derniers relevés : app-server bloqué, on le relance.
            process?.terminate()
            return
        }
        send(["id": nextId, "method": "account/rateLimits/read"])
        nextId += 1
    }

    func stop() {
        stopping = true
        pollTimer?.invalidate()
        process?.terminate()
    }

    private func send(_ message: [String: Any]) {
        guard let input, var data = try? JSONSerialization.data(withJSONObject: message) else { return }
        data.append(0x0A)
        try? input.write(contentsOf: data)
    }

    private func receive(_ data: Data, generation gen: Int) {
        guard gen == generation else { return }
        for line in lines.append(data) {
            handle(line)
        }
    }

    private func handle(_ line: Data) {
        switch CodexRateLimitsParser.parseLine(line, now: Date()) {
        case .rateLimits(let quota):
            store.codex = quota
            watchdog.didReceiveAnswer()
        case .error(_, let message):
            store.codex.error = message
            watchdog.didReceiveAnswer()
        case .other:
            break
        }
    }

    private func handleExit(generation gen: Int) {
        guard gen == generation, !stopping else { return }
        pollTimer?.invalidate()
        process = nil
        input = nil
        backoff.processExited(uptime: Date().timeIntervalSince(startedAt))
        store.codex.error = "Codex arrêté, relance…"
        scheduleRestart()
    }

    private func scheduleRestart() {
        guard !restartPending else { return }
        restartPending = true
        let delay = backoff.nextDelay()
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.restartPending = false
                guard !self.stopping, self.process == nil else { return }
                self.start()
            }
        }
    }
}
