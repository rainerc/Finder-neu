# Gemeinsame Hilfen für Sparkle (Updates), eingebunden von build-app.sh und release.sh.
# Sparkle kommt als Swift-Paket (Package.swift, feste Version); die Werkzeuge
# (generate_keys, sign_update, generate_appcast) liegen danach in .build/artifacts.

SPARKLE_BIN=".build/artifacts/sparkle/Sparkle/bin"

# Feed-Adressen: Betas lesen den Beta-Feed, ab 1.0 den normalen. Der letzte Eintrag im Beta-Feed
# ist 1.0, damit Tester automatisch auf die Vollversion wechseln (siehe docs/UPDATES.md).
SPARKLE_FEED_BETA="https://twinpanes.com/appcast-beta.xml"
SPARKLE_FEED_RELEASE="https://twinpanes.com/appcast.xml"

# Sparkle.framework in die App kopieren: sparkle_embed <App> <Ordner mit Sparkle.framework>
sparkle_embed() {
  local app="$1" src="$2/Sparkle.framework"
  [[ -d "$src" ]] || { echo "✗ Sparkle.framework fehlt in $2 (swift package resolve?)"; return 1; }
  mkdir -p "$app/Contents/Frameworks"
  ditto "$src" "$app/Contents/Frameworks/Sparkle.framework"
  # Die XPC-Dienste braucht Sparkle nur in Apps mit Sandbox; TwinPanes (direkte Version) hat keine.
  rm -rf "$app/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices"
  rm -rf "$app/Contents/Frameworks/Sparkle.framework/XPCServices"
}

# Sparkle-Teile von innen nach außen signieren (kein --deep): sparkle_sign <App> <Identität> [weitere codesign-Optionen]
# Muss VOR der Signatur der App selbst laufen. Identität „-“ = ad hoc.
sparkle_sign() {
  local app="$1" identity="$2"; shift 2
  local fw="$app/Contents/Frameworks/Sparkle.framework"
  [[ -d "$fw" ]] || return 0
  local opts=(--force --sign "$identity" "$@")
  [[ "$identity" != "-" ]] && opts+=(--options runtime)
  codesign "${opts[@]}" "$fw/Versions/B/Autoupdate"
  codesign "${opts[@]}" "$fw/Versions/B/Updater.app"
  codesign "${opts[@]}" "$fw"
}
