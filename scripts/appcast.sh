#!/bin/zsh
# Trägt eine fertige, notarisierte DMG in den Update-Feed (Sparkle-Appcast) ein.
# Erst nach ./scripts/release.sh aufrufen. Lädt nichts hoch: danach ./scripts/website.sh --hochladen.
#
#   ./scripts/appcast.sh            → Version aus project.yml, z. B. TwinPanes-1.0b1.dmg
#   ./scripts/appcast.sh 1.0b2      → build/release/TwinPanes-1.0b2.dmg
#
# Beta (…b<n>) → website/public/appcast-beta.xml
# Vollversion  → website/public/appcast.xml UND appcast-beta.xml (so wechseln Tester auf 1.0)
#
# Signiert wird mit dem privaten EdDSA-Schlüssel aus dem Schlüsselbund (generate_keys, siehe
# docs/UPDATES.md). Der Schlüssel verlässt den Schlüsselbund nicht.
# Versionshinweise (optional): docs/release-notes/<Version>.md, wird in den Feed eingebettet.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/sparkle-lib.sh

VERSION="${1:-$(awk -F'"' '/MARKETING_VERSION/ { print $2; exit }' project.yml)}"
DMG="build/release/TwinPanes-$VERSION.dmg"
SITE="website/public"
[[ -f "$DMG" ]] || { echo "✗ $DMG fehlt (erst ./scripts/release.sh $VERSION)"; exit 1; }
[[ -d "$SITE" ]] || { echo "✗ $SITE fehlt (Website-Ordner)"; exit 1; }
[[ -x "$SPARKLE_BIN/generate_appcast" ]] || swift package resolve

# Nur notarisierte DMGs veröffentlichen
spctl --assess --type open --context context:primary-signature "$DMG" 2>/dev/null \
  || { echo "✗ $DMG ist nicht notarisiert (release.sh ohne --no-notarize bauen)"; exit 1; }
# Cloudflare Workers liefern Dateien bis 25 MiB aus
SIZE=$(stat -f %z "$DMG")
(( SIZE < 25 * 1024 * 1024 )) || { echo "✗ $DMG ist größer als 25 MiB, Cloudflare liefert das nicht aus"; exit 1; }

if [[ "$VERSION" == *[0-9]b[0-9]* || "$VERSION" == *[Bb]eta* ]]; then
  FEEDS=(beta)
else
  FEEDS=(release beta)
fi

NOTES="docs/release-notes/$VERSION.md"
[[ -f "$NOTES" ]] || echo "⚠︎ Keine Versionshinweise ($NOTES), Sparkle zeigt dann nur die Versionsnummer."

mkdir -p "$SITE/downloads"
for FEED in $FEEDS; do
  if [[ $FEED == beta ]]; then NAME=appcast-beta.xml; else NAME=appcast.xml; fi
  DIR="build/updates/$FEED"   # Archiv je Feed: DMGs, Hinweise, bisheriger Feed (nicht im Git)
  mkdir -p "$DIR"
  # Bisherigen Feed übernehmen, damit ältere Einträge erhalten bleiben
  [[ -f "$SITE/$NAME" && ! -f "$DIR/$NAME" ]] && cp "$SITE/$NAME" "$DIR/$NAME"
  cp "$DMG" "$DIR/"
  [[ -f "$NOTES" ]] && cp "$NOTES" "$DIR/TwinPanes-$VERSION.md"
  echo "▸ $NAME: trage $VERSION ein …"
  "$SPARKLE_BIN/generate_appcast" \
    --download-url-prefix "https://twinpanes.com/downloads/" \
    --link "https://twinpanes.com/" \
    --embed-release-notes \
    --maximum-deltas 0 \
    --maximum-versions 3 \
    -o "$DIR/$NAME" \
    "$DIR"
  cp "$DIR/$NAME" "$SITE/$NAME"
  # Alle DMGs, auf die der Feed verweist, müssen auf der Website liegen
  for FILE in "$DIR"/TwinPanes-*.dmg; do
    cp "$FILE" "$SITE/downloads/"
  done
done

echo "✓ Feed aktualisiert: $(for F in $FEEDS; do [[ $F == beta ]] && print -n "appcast-beta.xml " || print -n "appcast.xml "; done)"
echo "  Prüfen: git diff $SITE/*.xml   Dann hochladen: ./scripts/website.sh --hochladen"
