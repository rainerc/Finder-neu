#!/bin/zsh
# Baut TwinPanes als echte, signierte .app (ohne Xcode-Projekt).
# Nötig, damit macOS die App als eigene App kennt und Berechtigungen
# (Netzwerkvolumes, lokales Netzwerk, Schreibtisch …) korrekt abfragt und speichert.
#
#   ./scripts/build-app.sh             → baut, installiert nach /Applications und startet
#   ./scripts/build-app.sh --no-install → nur build/TwinPanes.app bauen und von dort starten
#   ./scripts/build-app.sh --no-open    → bauen und installieren, nicht starten
#   ./scripts/build-app.sh --universal  → Universal-App (Apple Silicon + Intel), wie für die Weitergabe
#                                          (release.sh setzt das automatisch; sonst nur die eigene Architektur = schneller)
set -euo pipefail

cd "$(dirname "$0")/.."
source scripts/sparkle-lib.sh   # Updates (Sparkle): Einbetten, Signieren, Feed-Adressen

INSTALL=1; OPEN=1; UNIVERSAL=0
for arg in "$@"; do
  case "$arg" in
    --no-install) INSTALL=0 ;;
    --no-open) OPEN=0 ;;
    --universal) UNIVERSAL=1 ;;
  esac
done

# Schlägt der Bau fehl (z. B. Compilerfehler), bleibt die alte App installiert – deshalb deutlich melden,
# auch wenn die Ausgabe in eine Log-Datei umgeleitet wird (Kurzbefehl).
trap 'echo "✗ Bau fehlgeschlagen – die bisher installierte App wurde NICHT ersetzt."; \
  osascript -e "display alert \"TwinPanes: Bau fehlgeschlagen\" message \"Die alte Version ist noch installiert. Fehler siehe Terminal bzw. Log.\" giving up after 60" >/dev/null 2>&1 || true' ERR
COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unbekannt)"
echo "▸ Stand: Commit $COMMIT"
APP="build/TwinPanes.app"
PLIST="$APP/Contents/Info.plist"

# Version aus project.yml (MARKETING_VERSION des Ziels TwinPanes); release.sh kann sie per APP_VERSION vorgeben.
# Beta-Versionen (1.0b1, 1.0b2 …) schalten den Kompilierschalter BETA ein: „Beta“ im Fenstertitel und
# Über-Dialog, Laufzeit bis 31.03.2027, keine Lizenzprüfung (siehe Sources/FinderErsatz/App/Beta.swift).
VERSION="${APP_VERSION:-$(awk -F'"' '/MARKETING_VERSION/ { print $2; exit }' project.yml)}"
[[ -n "$VERSION" ]] || { echo "✗ Keine MARKETING_VERSION in project.yml gefunden"; false; }
SWIFT_ARGS=(-c release)
FEED_URL="$SPARKLE_FEED_RELEASE"
if [[ "$VERSION" == *[0-9]b[0-9]* || "$VERSION" == *[Bb]eta* ]]; then
  SWIFT_ARGS+=(-Xswiftc -DBETA)
  FEED_URL="$SPARKLE_FEED_BETA"
  echo "▸ Version $VERSION (Beta)"
else
  echo "▸ Version $VERSION"
fi
# Veröffentlichte Versionen (release.sh) nehmen nur Live-Lizenzen an, keine aus der Paddle-Sandbox
if [[ "${LIVE_LICENSE_ONLY:-0}" == 1 ]]; then
  SWIFT_ARGS+=(-Xswiftc -DLIVE_LICENSE_ONLY)
  echo "▸ Lizenzen: nur Live-Schlüssel"
fi
if [[ $UNIVERSAL == 1 ]]; then
  SWIFT_ARGS+=(--arch arm64 --arch x86_64)
  echo "▸ Kompiliere (Release, Universal: arm64 + x86_64) …"
else
  echo "▸ Kompiliere (Release, nur $(uname -m)) …"
fi
swift build "${SWIFT_ARGS[@]}"
BIN="$(swift build "${SWIFT_ARGS[@]}" --show-bin-path)/FinderErsatz"
ARCHS_FOUND="$(lipo -archs "$BIN")"
echo "▸ Architekturen: $ARCHS_FOUND"
if [[ $UNIVERSAL == 1 && ( " $ARCHS_FOUND " != *" arm64 "* || " $ARCHS_FOUND " != *" x86_64 "* ) ]]; then
  echo "✗ Programmdatei ist nicht universal: $ARCHS_FOUND"; false
fi

echo "▸ Erzeuge $APP …"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/FinderErsatz"
cp Support/Info.plist "$PLIST"
cp Support/FinderErsatz.sdef "$APP/Contents/Resources/"   # AppleScript-Schnittstelle (Hookmark)
# App-Icon: Support/AppIcon.icon (Icon Composer, Liquid Glass ab macOS 26). actool erzeugt daraus
# Assets.car (Ebenen für macOS 26, fertige Bilder für ältere Systeme) und AppIcon.icns.
# Ohne actool (keine Entwicklerwerkzeuge 26) bleibt das flache Support/AppIcon.icns (scripts/make-icon.swift).
ICON_TMP="$(mktemp -d)"
# Absoluter Pfad aus pwd -P: actool löst relative Pfade über $PWD auf, und das kann von einem
# aufrufenden Prozess veraltet geerbt sein ("Failed to create a catalog from the Icon Studio document").
if xcrun actool "$(pwd -P)/Support/AppIcon.icon" --compile "$ICON_TMP" --platform macosx --target-device mac \
     --minimum-deployment-target 14.0 --app-icon AppIcon --include-all-app-icons \
     --output-partial-info-plist "$ICON_TMP/partial.plist" --errors --warnings >"$ICON_TMP/actool.log" 2>&1 \
   && [[ -f "$ICON_TMP/Assets.car" ]]; then
  cp "$ICON_TMP/Assets.car" "$ICON_TMP/AppIcon.icns" "$APP/Contents/Resources/"
  ICON_FROM_ACTOOL=1
else
  echo "⚠ actool konnte Support/AppIcon.icon nicht übersetzen – nehme Support/AppIcon.icns"
  sed -n 1,20p "$ICON_TMP/actool.log"
  cp Support/AppIcon.icns "$APP/Contents/Resources/"
  ICON_FROM_ACTOOL=0
fi
rm -rf "$ICON_TMP"
cp -R Support/Localization/*.lproj "$APP/Contents/Resources/"   # Sprachen (de = Ausgangssprache, en)
cp -R Support/Help "$APP/Contents/Resources/"   # Hilfe (Hilfe → TwinPanes-Hilfe, ⌘?): Markdown je Sprache
sparkle_embed "$APP" "$(dirname "$BIN")"   # Updates: Sparkle.framework nach Contents/Frameworks
for STRINGS in "$APP"/Contents/Resources/*.lproj/*.strings; do
  plutil -lint -s "$STRINGS" || { echo "✗ Übersetzungsdatei fehlerhaft: $STRINGS"; false; }
done

pb() { /usr/libexec/PlistBuddy -c "$1" "$PLIST" >/dev/null 2>&1 || true; }
pb "Add :CFBundleExecutable string FinderErsatz"
pb "Add :CFBundlePackageType string APPL"
pb "Add :CFBundleDisplayName string TwinPanes"
pb "Add :CFBundleIconFile string AppIcon"
[[ $ICON_FROM_ACTOOL == 1 ]] && pb "Add :CFBundleIconName string AppIcon"   # Icon aus Assets.car (Liquid Glass)
pb "Add :CFBundleShortVersionString string $VERSION"
pb "Add :CFBundleVersion string $(git rev-list --count HEAD 2>/dev/null || echo 1)"
pb "Add :FEGitCommit string $COMMIT"
pb "Add :LSMinimumSystemVersion string 14.0"   # wie Package.swift (macOS 14 Sonoma)
pb "Add :LSApplicationCategoryType string public.app-category.productivity"
pb "Add :NSHighResolutionCapable bool true"
# Updates (Sparkle): Feed je nach Beta/Vollversion. SUPublicEDKey steht in Support/Info.plist
# (öffentlicher Schlüssel, darf ins Repo); fehlt er, bleibt die Update-Prüfung in der App aus.
pb "Add :SUFeedURL string $FEED_URL"
pb "Add :SUEnableSystemProfiling bool false"
if /usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" "$PLIST" >/dev/null 2>&1; then
  echo "▸ Updates: $FEED_URL"
else
  echo "⚠︎ Updates aus: kein SUPublicEDKey in Support/Info.plist (siehe docs/UPDATES.md)"
fi

# AppleScript-Wörterbuch prüfen (für Hookmark)
if sdef "$APP" >/dev/null 2>&1; then
  echo "✓ AppleScript-Wörterbuch OK"
else
  echo "⚠︎ AppleScript-Wörterbuch fehlerhaft:"; sdef "$APP" 2>&1 | head -5 || true
fi

# Immer dasselbe Zertifikat (per SHA-1 fest gewählt) → gleiche „Designated Requirement“ →
# macOS behält erteilte Berechtigungen (Netzwerkvolumes, Festplattenvollzugriff) über Neubauten hinweg.
# Das einmal gewählte Zertifikat wird in .signing-identity gemerkt (nicht im Git), damit nie
# versehentlich ein anderes genommen wird (z. B. wenn ein zweites Zertifikat dazukommt).
IDENTITIES="$(security find-identity -v -p codesigning | grep -E 'Apple Development|Developer ID Application' || true)"
IDENTITY_HASH=""
if [[ -f .signing-identity ]]; then
  PINNED="$(head -1 .signing-identity | tr -d '[:space:]')"
  if echo "$IDENTITIES" | grep -q "$PINNED"; then
    IDENTITY_HASH="$PINNED"
  else
    echo "⚠︎ Gemerktes Zertifikat $PINNED nicht mehr gültig – wähle neu (Berechtigungen müssen dann einmal neu erteilt werden)."
  fi
fi
if [[ -z "$IDENTITY_HASH" ]]; then
  # Bevorzugt „Apple Development“, bei mehreren das erste nach Hash sortiert (stabil).
  IDENTITY_HASH="$( (echo "$IDENTITIES" | grep 'Apple Development'; echo "$IDENTITIES" | grep 'Developer ID Application') \
    | awk 'NF {print $2}' | head -1)"
  [[ -n "$IDENTITY_HASH" ]] && echo "$IDENTITY_HASH" > .signing-identity
fi
IDENTITY_NAME="$(echo "$IDENTITIES" | grep "$IDENTITY_HASH" | sed -E 's/.*"(.*)"/\1/' | head -1)"
if [[ -n "$IDENTITY_HASH" ]]; then
  echo "▸ Signiere mit: $IDENTITY_NAME ($IDENTITY_HASH)"
  sparkle_sign "$APP" "$IDENTITY_HASH" --timestamp=none
  codesign --force --options runtime --timestamp=none --entitlements Support/TwinPanes.entitlements --identifier "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' Support/Info.plist)" --sign "$IDENTITY_HASH" "$APP"
else
  echo "⚠︎ Kein Entwicklerzertifikat gefunden – ad-hoc-Signatur. Berechtigungen gehen bei jedem Neubau verloren!"
  echo "  (Xcode → Einstellungen → Accounts → Zertifikate verwalten → „Apple Development“ anlegen)"
  sparkle_sign "$APP" -
  codesign --force --sign - "$APP"
fi
DR="$(codesign -d -r- "$APP" 2>&1 | sed -n 's/^designated => //p')"
echo "▸ Designated Requirement: $DR"
# Warnen, wenn sich die Signatur-Anforderung gegenüber dem letzten Bau geändert hat –
# genau dann verwirft macOS erteilte Berechtigungen.
if [[ -f build/.last-dr && "$(cat build/.last-dr)" != "$DR" ]]; then
  echo "⚠︎ Designated Requirement hat sich geändert! Vorher: $(cat build/.last-dr)"
  echo "  macOS fragt Berechtigungen (Netzwerkvolumes, Festplattenvollzugriff) deshalb neu ab."
fi
echo "$DR" > build/.last-dr

# Laufende App beenden, bevor sie ersetzt wird (nicht bei --no-install, z. B. aus release.sh).
if [[ $INSTALL == 1 ]]; then
  # Nur die direkte Version beenden: Die Store-Version aus TestFlight heißt ebenfalls FinderErsatz,
  # liegt aber als „TwinPanes Store.app“ daneben und läuft weiter.
  pkill -f 'TwinPanes\.app/Contents/MacOS/(FinderErsatz|TwinPanes)$' 2>/dev/null || true
  pkill -f '\.build/.*/FinderErsatz' 2>/dev/null || true   # auch Test-Builds (swift run / .build/debug)
  sleep 0.5
fi

TARGET="$APP"
if [[ $INSTALL == 1 ]]; then
  TARGET="/Applications/TwinPanes.app"
  # TestFlight installiert die Store-Version (de.clodius.twinfold.store) ebenfalls als TwinPanes.app.
  # Nicht löschen, sondern beiseite legen, damit beide Ausgaben nebeneinander laufen.
  STORE_APP="/Applications/TwinPanes Store.app"
  if [[ -d "$TARGET" ]] && [[ "$(defaults read "$TARGET/Contents/Info" CFBundleIdentifier 2>/dev/null)" == *.store ]]; then
    # Store-Programm heißt TwinPanes; läuft es weiter, öffnet „open“ später nur diesen Prozess
    osascript -e 'tell application id "de.clodius.twinfold.store" to quit' >/dev/null 2>&1 || true
    sleep 1
    pkill -f 'TwinPanes\.app/Contents/MacOS/TwinPanes$' 2>/dev/null || true
    rm -rf "$STORE_APP"
    mv "$TARGET" "$STORE_APP"
    echo "▸ Store-Version beiseite gelegt: $STORE_APP"
  fi
  rm -rf "$TARGET"
  cp -R "$APP" "$TARGET"
  # Launch Services neu informieren (Name, AppleScript-Wörterbuch), Build-Kopie abmelden
  LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  # Alte Installationen unter früheren Namen (TwinFolders, Twinfold, Finder-Ersatz) entfernen (gleiche Bundle-ID → Einstellungen und Berechtigungen bleiben)
  for OLD in "/Applications/TwinFolders.app" "build/TwinFolders.app" "/Applications/Twinfold.app" "build/Twinfold.app" "/Applications/Finder-Ersatz.app" "build/Finder-Ersatz.app"; do
    if [[ -d "$OLD" ]]; then
      "$LSREGISTER" -u "$OLD" >/dev/null 2>&1 || true
      rm -rf "$OLD"
      echo "▸ Alte App entfernt: $OLD"
    fi
  done
  "$LSREGISTER" -u "$PWD/$APP" >/dev/null 2>&1 || true
  # Auch die Release-Kopie (Developer ID) abmelden: Sonst nimmt „+“ unter Festplattenvollzugriff
  # womöglich diese Kopie, und die Freigabe passt nicht zur installierten App (Apple Development)
  "$LSREGISTER" -u "$PWD/build/release/TwinPanes.app" >/dev/null 2>&1 || true
  "$LSREGISTER" -f "$TARGET" >/dev/null 2>&1 || true
  touch "$TARGET"   # Dock/Finder zeigen das neue Icon sofort
  # Spotlight sofort neu einlesen lassen – nach dem Löschen und Neukopieren fehlte die App sonst im Index
  mdimport "$TARGET" >/dev/null 2>&1 || true
  echo "✓ Installiert: $TARGET"
fi
echo "✓ Fertig (Commit $COMMIT)"
if [[ $OPEN == 1 ]]; then
  open "$TARGET"
fi
exit 0
