#!/bin/bash
# Mac-App-Store-Version von TwinPanes bauen (Xcode-Ziel „TwinPanesAppStore“, Sandbox, Schalter APPSTORE).
#
#   ./scripts/build-appstore.sh test      Sandbox-Testbau (Debug) bauen und starten – zum Ausprobieren auf dem Mac
#   ./scripts/build-appstore.sh archive   Release-Archiv + signiertes .pkg für den Store in build/appstore/
#   ./scripts/build-appstore.sh upload    wie archive, danach direkt zu App Store Connect hochladen
#
# Voraussetzungen: Xcode, `brew install xcodegen`, Team-ID (developer.apple.com → Mitgliedschaft) einmalig in
# .team-id speichern (nicht im Git) oder als TEAM_ID=… übergeben. Für archive/upload zusätzlich die App mit der
# Bundle-ID de.clodius.twinfold.store in App Store Connect angelegt (siehe docs/APPSTORE.md).
# Die direkte Version baut weiter ./scripts/build-app.sh – beide Versionen können nebeneinander installiert sein.
set -euo pipefail
cd "$(dirname "$0")/.."

MODE="${1:-test}"
OUT="build/appstore"
DERIVED="$OUT/DerivedData"
SCHEME="TwinPanesAppStore"
mkdir -p "$OUT"

fail() { echo "❌ $*" >&2; osascript -e "display alert \"TwinPanes (App Store): Bau fehlgeschlagen\" message \"$*\"" >/dev/null 2>&1 || true; exit 1; }

command -v xcodegen >/dev/null || fail "xcodegen fehlt: brew install xcodegen"
command -v xcodebuild >/dev/null || fail "Xcode fehlt (xcode-select --install reicht nicht, volles Xcode nötig)"

TEAM="${TEAM_ID:-$(cat .team-id 2>/dev/null || true)}"
[ -n "$TEAM" ] || fail "Team-ID fehlt. Einmalig: echo XXXXXXXXXX > .team-id (developer.apple.com → Account → Mitgliedschaft)"

# Build-Nummer: Anzahl der Commits (steigt mit jedem Commit, App Store Connect verlangt steigende Nummern)
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"

echo "▶︎ Xcode-Projekt erzeugen (xcodegen)"
xcodegen generate --quiet || fail "xcodegen generate"

COMMON=(-project FinderErsatz.xcodeproj -scheme "$SCHEME" -derivedDataPath "$DERIVED"
        DEVELOPMENT_TEAM="$TEAM" CURRENT_PROJECT_VERSION="$BUILD_NUMBER")
# Nur für den Store: Xcode darf im Entwicklerkonto Zertifikate, App-ID und Profile anlegen. Der Testbau darf das
# nicht (er braucht kein Profil und soll im Konto nichts verändern).
if [ "$MODE" != test ]; then COMMON+=(-allowProvisioningUpdates); fi

case "$MODE" in
  test)
    echo "▶︎ Sandbox-Testbau (Debug)"
    xcodebuild "${COMMON[@]}" -configuration Debug build | tail -n 20 || fail "xcodebuild build"
    APP="$DERIVED/Build/Products/Debug/TwinPanes.app"
    [ -d "$APP" ] || fail "App nicht gefunden: $APP"
    echo "▶︎ Prüfen: Sandbox-Berechtigungen"
    codesign -d --entitlements - "$APP" 2>/dev/null | grep -E 'app-sandbox|user-selected|bookmarks|network' || true
    pkill -x TwinPanes 2>/dev/null || true
    open "$APP"
    echo "✅ Gestartet: $APP"
    echo "   Container (Einstellungen/Daten): ~/Library/Containers/de.clodius.twinfold.store"
    ;;
  archive|upload)
    ARCHIVE="$OUT/TwinPanes.xcarchive"
    rm -rf "$ARCHIVE" "$OUT/export"
    echo "▶︎ Release-Archiv (Build $BUILD_NUMBER)"
    xcodebuild "${COMMON[@]}" -configuration Release -archivePath "$ARCHIVE" archive | tail -n 20 || fail "xcodebuild archive"
    [ -d "$ARCHIVE" ] || fail "Archiv fehlt"
    OPTIONS="$OUT/ExportOptions.plist"
    cp Support/ExportOptions-AppStore.plist "$OPTIONS"
    /usr/libexec/PlistBuddy -c "Add :teamID string $TEAM" "$OPTIONS"
    if [ "$MODE" = upload ]; then
      /usr/libexec/PlistBuddy -c "Set :destination upload" "$OPTIONS"
      echo "▶︎ Hochladen zu App Store Connect"
    else
      echo "▶︎ Exportieren (.pkg)"
    fi
    xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$OUT/export" -exportOptionsPlist "$OPTIONS" \
      -allowProvisioningUpdates | tail -n 20 || fail "Export/Upload"
    if [ "$MODE" = upload ]; then
      echo "✅ Hochgeladen (Build $BUILD_NUMBER). In App Store Connect → TestFlight erscheint er nach der Verarbeitung."
    else
      echo "✅ Fertig: $OUT/export (mit Transporter oder ./scripts/build-appstore.sh upload hochladen)"
    fi
    ;;
  *)
    echo "Aufruf: $0 test|archive|upload" >&2; exit 2 ;;
esac
