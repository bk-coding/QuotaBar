# QuotaBar

Your **Claude Code** and **Codex** subscription quotas, always visible in the macOS menu bar — no click needed.

```
✳ 72·18  ◎ 84·13
```

`✳` Claude Code, `◎` Codex. For each: the 5-hour window, then the weekly window, in percent used.
Orange from 80 %, red from 95 %, grey when the data is more than 30 minutes old, `—` when unavailable. After your Mac wakes from sleep, the Claude figures stay grey until the next Claude Code request refreshes them; the tooltip and the menu say so.
Click for details: time until each reset, and how fresh the data is.

> The interface is in French (« reset dans 1 h 12 », « mis à jour il y a 2 min »).

## Why

While you code, a glance at the menu bar is all it takes to know where you stand. QuotaBar keeps the numbers on screen and relies **only on official, documented interfaces** — no scraping, no private HTTP endpoints, no tokens read from your keychain — so it keeps working when providers change their internals.

## Data sources

| | Source | Freshness |
|---|---|---|
| Claude Code | The `rate_limits` field Claude Code passes to your [status line command](https://code.claude.com/docs/en/statusline) | Updated on every Claude Code response |
| Codex | `codex app-server` (the CLI's official JSON-RPC interface): `account/rateLimits/read` every 60 s, plus `account/rateLimits/updated` notifications | ≤ 60 s |

Notes:

- Claude usage made outside Claude Code (claude.ai, desktop app) shows up at the next Claude Code response.
- With several Claude Code sessions open, an idle session may report older numbers. QuotaBar dates each capture by the session's last response (its `transcript_path`), keeps the most recent window and never lowers usage within the same window.
- Sessions driven remotely from the Claude mobile app (Remote Control) update the numbers too.

## Requirements

- macOS 26 or later, Apple Silicon or Intel
- Xcode or the Swift 6 toolchain (only to build from source)
- Claude Code with a Pro or Max subscription
- Codex CLI, logged in with ChatGPT (`codex login`). QuotaBar looks for it in `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`, `~/.npm-global/bin`, `~/.bun/bin`, `~/.volta/bin`, then `PATH`. Set `QUOTABAR_CODEX_BINARY` to override.

## Install

### Download

1. Download `QuotaBar-<version>.zip` from the [latest release](https://github.com/bk-coding/QuotaBar/releases/latest) and unzip it.
2. Move `QuotaBar.app` to `/Applications` (or `~/Applications`) and open it.

Releases are signed with a Developer ID and notarized by Apple: macOS opens them without warnings.

### Build from source

```sh
git clone https://github.com/bk-coding/QuotaBar.git
cd QuotaBar
./scripts/build-app.sh            # universal build, ad-hoc signed, installed to ~/Applications/QuotaBar.app
open ~/Applications/QuotaBar.app
```

Source builds are ad-hoc signed. To sign and notarize with your own Developer ID, see the header of `scripts/build-app.sh`.

### First run

In the QuotaBar menu:

1. Click **« Status line Claude Code non branchée — Brancher »**. This backs up `~/.claude/settings.json` and points `statusLine` to QuotaBar's script. Your existing status line command is saved and still drives what your terminal shows.
2. Optionally tick **« Lancer à l'ouverture de session »** to start QuotaBar at login.

The Claude numbers appear after the next Claude Code response.

## How the status line hook works

`~/Library/Application Support/QuotaBar/quotabar-statusline`:

1. saves the JSON Claude Code sends (only when it contains `rate_limits`) to `claude.json`, atomically;
2. runs your original status line command, stored in `display-command`, with the same input, so your terminal display is unchanged;
3. always exits 0 and makes no network call.

## Uninstall

1. QuotaBar menu → untick « Lancer à l'ouverture de session », then quit.
2. In `~/.claude/settings.json`, set `statusLine.command` back to the content of `~/Library/Application Support/QuotaBar/display-command` (or restore a `settings.json.bak-quotabar-*` backup).
3. Delete `~/Applications/QuotaBar.app` and `~/Library/Application Support/QuotaBar`.

## Development

```sh
swift test                                   # core logic: parsing, display rules, merging, supervision
scripts/tests/codex-recovery-check.sh "$(swift build --show-bin-path)/QuotaBar"   # manual: Codex recovery
```

- `Sources/QuotaBarCore` — pure, tested logic.
- `Sources/QuotaBar` — AppKit menu bar app (`NSStatusItem`), file watcher for Claude, `codex app-server` client.

## License

MIT
