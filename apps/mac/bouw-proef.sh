#!/bin/sh
# Proefbouw van Melo voor Mac voor deze Mac (5 nov 2026): zoals bouw-direct.sh, met het ontwikkelcertificaat en een bouwnummer,
# gecontroleerd met check-secrets. Zet de bouw daarna in /Applications. Zonder NS-sleutel: die zou in de Info.plist staan van
# een app die iedereen kan downloaden (check-secrets hield hem tegen), dus NS staat op de Mac nog uit.
#   sh bouw-proef.sh 61
set -e
cd "$(dirname "$0")"
BOUW="${1:?bouwnummer}"
node "${KAMELO_EXT:-$HOME/KAMELO}/tools/pack.mjs" --safari --out safari-extensie > /dev/null
xcodegen generate -q --spec project-direct.yml
mkdir -p build-direct
xcodebuild -project Melo.xcodeproj -scheme Melo -configuration Release -derivedDataPath build-direct/dd \
  -allowProvisioningUpdates -skipMacroValidation CURRENT_PROJECT_VERSION="$BOUW" build > build-direct/log$BOUW.txt 2>&1 \
  || { grep -E "error:" build-direct/log$BOUW.txt | head -20; echo "Bouwen mislukt (build-direct/log$BOUW.txt)."; exit 1; }
APP=build-direct/dd/Build/Products/Release/Melo.app
codesign --verify --strict "$APP"
codesign -d --entitlements - "$APP" 2>/dev/null | grep -q app-sandbox && { echo "Fout: zandbak in de kamelo.eu-versie."; exit 1; }
node ../../tools/check-secrets.mjs "$APP" > /dev/null
osascript -e 'tell application "Melo" to quit' 2>/dev/null || true
while pgrep -x Melo > /dev/null; do :; done
[ -d /Applications/Melo.app ] && osascript -e 'tell application "Finder" to delete (POSIX file "/Applications/Melo.app" as alias)' > /dev/null
ditto "$APP" /Applications/Melo.app && open /Applications/Melo.app
echo "Bouw $BOUW staat in /Applications."
