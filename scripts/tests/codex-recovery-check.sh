#!/bin/sh
# Vérifie que QuotaBar récupère Codex quand le binaire réapparaît (via « Rafraîchir Codex »).
BIN="$1"; T=$(mktemp -d); rm -f "$T/codex"
pkill -x QuotaBar; sleep 1
QUOTABAR_CODEX_BINARY="$T/codex" "$BIN" >/dev/null 2>&1 &
sleep 3
ax() { osascript -e 'tell application "System Events" to tell process "QuotaBar" to get entire contents' 2>/dev/null | tr ',' '\n' | grep -E "menu bar item ✳" | head -1 | sed 's/ of menu bar 1.*//; s/.*menu bar item //'; }
echo "avant : $(ax)"
ln -s "$HOME/.local/bin/codex" "$T/codex"
osascript -e 'tell application "System Events" to tell process "QuotaBar"' -e 'click menu bar item 1 of menu bar 1' -e 'delay 0.5' -e 'click (first menu item of menu 1 of menu bar item 1 of menu bar 1 whose name is "Rafraîchir Codex")' -e 'end tell' >/dev/null 2>&1
sleep 8
echo "après : $(ax)"
pkill -x QuotaBar; rm -rf "$T"
