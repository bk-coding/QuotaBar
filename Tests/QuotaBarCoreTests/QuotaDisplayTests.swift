import Foundation
import Testing
@testable import QuotaBarCore

struct QuotaDisplayTests {
    // 2026-12-10 12:00:00 UTC = 13:00 à Paris, un jeudi
    let now = Date(timeIntervalSince1970: 1796904000)
    var paris: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }
    let fr = Locale(identifier: "fr_FR")

    func display(_ pct: Double, resetIn: TimeInterval = 3600, updatedAgo: TimeInterval = 10) -> WindowDisplay {
        QuotaDisplay.window(QuotaWindow(usedPercent: pct, resetsAt: now.addingTimeInterval(resetIn)),
                            updatedAt: now.addingTimeInterval(-updatedAgo), now: now, calendar: paris, locale: fr)
    }

    @Test func levels() {
        #expect(display(50).level == .normal)
        #expect(display(79.4).level == .normal)
        #expect(display(79.6) == WindowDisplay(percentText: "80", level: .warning, resetText: "reset dans 1 h 00 (14:00)"))
        #expect(display(94).level == .warning)
        #expect(display(95).level == .critical)
        #expect(display(100).level == .critical)
    }

    @Test func resetPassedShowsZero() {
        let d = display(90, resetIn: -60, updatedAgo: 7200)
        #expect(d.percentText == "0")
        #expect(d.level == .normal)
        #expect(d.resetText == nil)
    }

    @Test func staleAfter30Minutes() {
        #expect(display(50, updatedAgo: 1801).level == .stale)
        #expect(display(99, updatedAgo: 1801).level == .stale)
        #expect(display(50, updatedAgo: 1799).level == .normal)
    }

    @Test func missingWindow() {
        let d = QuotaDisplay.window(nil, updatedAt: now, now: now, calendar: paris, locale: fr)
        #expect(d == WindowDisplay(percentText: "—", level: .unavailable, resetText: nil))
    }

    @Test func resetTextFormats() {
        func text(_ t: TimeInterval) -> String {
            QuotaDisplay.resetText(now.addingTimeInterval(t), now: now, calendar: paris, locale: fr)
        }
        #expect(text(38 * 60) == "reset dans 38 min")
        #expect(text(72 * 60) == "reset dans 1 h 12 (14:12)")
        #expect(text(65 * 60) == "reset dans 1 h 05 (14:05)")
        #expect(text(20) == "reset dans moins d’1 min")
        // dimanche 13 décembre 08:00 UTC = 09:00 Paris
        #expect(text(3 * 86400 - 4 * 3600) == "reset dim. 09:00")
    }

    @Test func updatedTextFormats() {
        #expect(QuotaDisplay.updatedText(now.addingTimeInterval(-20), now: now) == "mis à jour il y a 20 s")
        #expect(QuotaDisplay.updatedText(now.addingTimeInterval(-120), now: now) == "mis à jour il y a 2 min")
        #expect(QuotaDisplay.updatedText(now.addingTimeInterval(-3700), now: now) == "mis à jour il y a 1 h")
        #expect(QuotaDisplay.updatedText(nil, now: now) == "jamais mis à jour")
    }

    @Test func menuBarText() {
        let reset = now.addingTimeInterval(3600)
        let claude = ProviderQuota(fiveHour: QuotaWindow(usedPercent: 72.4, resetsAt: reset),
                                   weekly: QuotaWindow(usedPercent: 18, resetsAt: reset), updatedAt: now)
        let codex = ProviderQuota(fiveHour: QuotaWindow(usedPercent: 84, resetsAt: reset),
                                  weekly: QuotaWindow(usedPercent: 13, resetsAt: reset), updatedAt: now)
        let segs = QuotaDisplay.menuBarSegments(claude: claude, codex: codex, now: now)
        #expect(segs.map(\.text).joined() == "✳ 72·18  ◎ 84·13")
        #expect(segs.first { $0.text == "84" }?.level == .warning)
        #expect(QuotaDisplay.menuBarSegments(claude: .empty, codex: codex, now: now).map(\.text).joined() == "✳ —·—  ◎ 84·13")
    }
}
