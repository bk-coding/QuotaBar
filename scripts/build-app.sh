#!/bin/sh
# Construit QuotaBar.app (universel arm64 + x86_64, signature ad hoc).
# Par défaut l'installe dans ~/Applications ; --no-install pour seulement construire build/QuotaBar.app.
set -eu
cd "$(dirname "$0")/.."
install=1
[ "${1:-}" = "--no-install" ] && install=0

archs="--arch arm64 --arch x86_64"
swift build -c release $archs
bin="$(swift build -c release $archs --show-bin-path)/QuotaBar"

app=build/QuotaBar.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/QuotaBar"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/quotabar-statusline "$app/Contents/Resources/quotabar-statusline"
chmod 755 "$app/Contents/Resources/quotabar-statusline"
codesign --force -s - "$app"
codesign -v "$app"
echo "Construit : $app ($(lipo -archs "$app/Contents/MacOS/QuotaBar"))"

[ "$install" -eq 1 ] || exit 0
pkill -x QuotaBar 2>/dev/null && sleep 1 || true
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/QuotaBar.app"
cp -R "$app" "$HOME/Applications/QuotaBar.app"
echo "Installé : $HOME/Applications/QuotaBar.app"
