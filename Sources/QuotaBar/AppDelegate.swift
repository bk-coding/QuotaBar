import AppKit
import QuotaBarCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = QuotaStore()
    private var statusItem: NSStatusItem?
    private lazy var claude = ClaudeSource(store: store)
    private lazy var codex = CodexAppServerClient(store: store)
    private var tick: Timer?
    private var openMenu: NSMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installStatusLineScript()
        TempFileJanitor.removeStale(in: Paths.supportDir, olderThan: 3600, now: Date())
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item

        store.onChange = { [weak self] in self?.updateTitle() }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
        claude.start()
        codex.start()
        checkStatusLine()
        updateTitle()

        // Mode .common : le minuteur tourne aussi pendant que le menu est ouvert.
        let tick = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.onTick() }
        }
        RunLoop.main.add(tick, forMode: .common)
        self.tick = tick
    }

    private func onTick() {
        checkStatusLine()
        updateTitle()
        TempFileJanitor.removeStale(in: Paths.supportDir, olderThan: 3600, now: Date())
        if let openMenu {
            menuNeedsUpdate(openMenu)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        codex.stop()
    }

    func menuWillOpen(_ menu: NSMenu) {
        openMenu = menu
    }

    func menuDidClose(_ menu: NSMenu) {
        openMenu = nil
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        MenuBuilder.populate(menu, store: store, now: Date(), target: self,
                             loginEnabled: SMAppService.mainApp.status == .enabled)
    }

    @objc private func didWake(_ notification: Notification) {
        store.lastWake = Date()
    }

    private func updateTitle() {
        let awaiting = store.claudeAwaiting
        statusItem?.button?.attributedTitle = MenuBuilder.title(claude: store.claude, codex: store.codex, now: Date(),
                                                                claudeAwaiting: awaiting)
        statusItem?.button?.toolTip = awaiting
            ? "Claude : " + QuotaDisplay.awaitingTitle.dropFirst(2) + ". " + QuotaDisplay.awaitingHint
            : nil
    }

    private func checkStatusLine() {
        let data = (try? Data(contentsOf: Paths.claudeSettings)) ?? Data()
        store.statusLineInstalled = StatusLineConfig.isInstalled(settingsData: data,
                                                                 scriptPath: Paths.statusLineScript.path)
    }

    /// Copie le script de status line du bundle vers ~/Library/Application Support/QuotaBar.
    private func installStatusLineScript() {
        guard let bundled = Bundle.main.url(forResource: "quotabar-statusline", withExtension: nil),
              let data = try? Data(contentsOf: bundled) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: Paths.supportDir, withIntermediateDirectories: true)
        if (try? Data(contentsOf: Paths.statusLineScript)) != data {
            try? data.write(to: Paths.statusLineScript, options: .atomic)
        }
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: Paths.statusLineScript.path)
    }

    @objc func refreshCodex() {
        codex.refresh()
    }

    @objc func repairStatusLine() {
        do {
            try StatusLineConfig.repair(settingsURL: Paths.claudeSettings,
                                        scriptPath: Paths.statusLineScript.path,
                                        displayCommandURL: Paths.displayCommand, now: Date())
        } catch {
            NSSound.beep()
        }
        checkStatusLine()
    }

    @objc func toggleLoginItem() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            NSSound.beep()
        }
    }
}
