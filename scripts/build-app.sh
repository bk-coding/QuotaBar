#!/bin/sh
# Construit QuotaBar.app (universel arm64 + x86_64).
#
#   ./scripts/build-app.sh                 construit, signe ad hoc, installe dans ~/Applications
#   ./scripts/build-app.sh --no-install    construit seulement build/QuotaBar.app
#
# Distribution (Developer ID + notarisation Apple) :
#   QUOTABAR_SIGN_IDENTITY="Developer ID Application: Nom (TEAMID)" \
#   QUOTABAR_NOTARY_PROFILE=profil-notarytool \
#   ./scripts/build-app.sh --no-install
# Le profil se crée avec `xcrun notarytool store-credentials`.
set -eu
cd "$(dirname "$0")/.."
install=1
[ "${1:-}" = "--no-install" ] && install=0
identity="${QUOTABAR_SIGN_IDENTITY:-}"
profile="${QUOTABAR_NOTARY_PROFILE:-}"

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

if [ -n "$identity" ]; then
    # Hardened runtime + horodatage : requis par la notarisation.
    codesign --force --options runtime --timestamp -s "$identity" "$app"
else
    codesign --force -s - "$app"
fi
codesign --verify --strict "$app"
echo "Construit : $app ($(lipo -archs "$app/Contents/MacOS/QuotaBar"))"

if [ -n "$profile" ]; then
    [ -n "$identity" ] || { echo "La notarisation exige QUOTABAR_SIGN_IDENTITY." >&2; exit 1; }
    submission=build/QuotaBar-notarize.zip
    rm -f "$submission"
    ditto -c -k --keepParent "$app" "$submission"
    xcrun notarytool submit "$submission" --keychain-profile "$profile" --wait
    rm -f "$submission"
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    spctl --assess --type execute -vv "$app"
fi

[ "$install" -eq 1 ] || exit 0
was_running=0
pkill -x QuotaBar 2>/dev/null && was_running=1 && sleep 1 || true
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/QuotaBar.app"
cp -R "$app" "$HOME/Applications/QuotaBar.app"
echo "Installé : $HOME/Applications/QuotaBar.app"
[ "$was_running" -eq 0 ] || open "$HOME/Applications/QuotaBar.app"
