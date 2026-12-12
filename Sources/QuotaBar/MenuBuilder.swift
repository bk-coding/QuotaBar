import AppKit
import QuotaBarCore

@MainActor
enum MenuBuilder {
    static func color(for level: QuotaLevel) -> NSColor {
        switch level {
        case .normal: .labelColor
        case .warning: .systemOrange
        case .critical: .systemRed
        case .stale, .unavailable: .tertiaryLabelColor
        }
    }

    static func title(claude: ProviderQuota, codex: ProviderQuota, now: Date, claudeAwaiting: Bool) -> NSAttributedString {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 0, weight: .medium)
        let result = NSMutableAttributedString()
        for segment in QuotaDisplay.menuBarSegments(claude: claude, codex: codex, now: now,
                                                                claudeAwaiting: claudeAwaiting) {
            result.append(NSAttributedString(string: segment.text, attributes: [
                .font: font, .foregroundColor: color(for: segment.level),
            ]))
        }
        return result
    }

    static func populate(_ menu: NSMenu, store: QuotaStore, now: Date, target: AnyObject,
                         loginEnabled: Bool) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        section(menu, name: "Claude Code", quota: store.claude, now: now, awaiting: store.claudeAwaiting)
        menu.addItem(.separator())
        let codexName = store.codex.plan.map { "Codex (\($0))" } ?? "Codex"
        section(menu, name: codexName, quota: store.codex, now: now)
        menu.addItem(.separator())

        if !store.statusLineInstalled {
            let repair = NSMenuItem(title: "⚠︎ Status line Claude Code non branchée — Brancher",
                                    action: #selector(AppDelegate.repairStatusLine), keyEquivalent: "")
            repair.target = target
            menu.addItem(repair)
            menu.addItem(.separator())
        }

        let refresh = NSMenuItem(title: "Rafraîchir Codex", action: #selector(AppDelegate.refreshCodex),
                                 keyEquivalent: "r")
        refresh.target = target
        menu.addItem(refresh)
        let login = NSMenuItem(title: "Lancer à l’ouverture de session",
                               action: #selector(AppDelegate.toggleLoginItem), keyEquivalent: "")
        login.target = target
        login.state = loginEnabled ? .on : .off
        menu.addItem(login)
        let quit = NSMenuItem(title: "Quitter QuotaBar", action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "q")
        menu.addItem(quit)
    }

    private static func section(_ menu: NSMenu, name: String, quota: ProviderQuota, now: Date,
                                awaiting: Bool = false) {
        let header = NSMenuItem(title: name, action: nil, keyEquivalent: "")
        header.attributedTitle = NSAttributedString(string: name, attributes: [
            .font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize),
        ])
        menu.addItem(header)
        for (label, window) in [("5 h", quota.fiveHour), ("Semaine", quota.weekly)] {
            var display = QuotaDisplay.window(window, updatedAt: quota.updatedAt, now: now)
            if awaiting { display.level = .stale }
            menu.addItem(line(label: label, display: display))
        }
        if awaiting {
            menu.addItem(info(QuotaDisplay.awaitingTitle, color: .systemOrange))
            menu.addItem(info(QuotaDisplay.awaitingHint, color: .labelColor))
        }
        menu.addItem(info(QuotaDisplay.updatedText(quota.updatedAt, now: now)))
        if let error = quota.error {
            menu.addItem(info("⚠︎ " + error))
        }
    }

    private static func line(label: String, display: WindowDisplay) -> NSMenuItem {
        let font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let padded = label.padding(toLength: 8, withPad: " ", startingAt: 0)
        let pct = display.percentText == "—" ? "  —" : String(repeating: " ", count: max(0, 3 - display.percentText.count)) + display.percentText + " %"
        let text = NSMutableAttributedString(string: "  " + padded, attributes: [.font: font])
        text.append(NSAttributedString(string: pct, attributes: [
            .font: font, .foregroundColor: color(for: display.level),
        ]))
        if let reset = display.resetText {
            text.append(NSAttributedString(string: "   " + reset, attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize), .foregroundColor: NSColor.secondaryLabelColor,
            ]))
        }
        let item = NSMenuItem(title: text.string, action: nil, keyEquivalent: "")
        item.attributedTitle = text
        return item
    }

    private static func info(_ string: String, color: NSColor = .secondaryLabelColor) -> NSMenuItem {
        let item = NSMenuItem(title: string, action: nil, keyEquivalent: "")
        item.attributedTitle = NSAttributedString(string: "  " + string, attributes: [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: color,
        ])
        return item
    }
}
