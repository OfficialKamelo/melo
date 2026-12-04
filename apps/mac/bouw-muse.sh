#!/bin/sh
# Debug-bouw van de Muse-functies (28 nov 2026) in een eigen map, zoals de testversie van tinfoil-mac (build-tinfoil):
# de kamelo.eu-versie (project-direct.yml), Debug, in build-muse/. Vervangt geen geïnstalleerde Melo en installeert niets.
set -e
cd "$(dirname "$0")"
[ -f safari-extensie/manifest.json ] || node "${KAMELO_EXT:-$HOME/KAMELO}/tools/pack.mjs" --safari --out safari-extensie > /dev/null
xcodegen generate -q --spec project-direct.yml
mkdir -p build-muse
xcodebuild -project Melo.xcodeproj -scheme Melo -configuration Debug -derivedDataPath build-muse \
  -allowProvisioningUpdates -skipMacroValidation build > build-muse/log.txt 2>&1 \
  || { grep -E "error:" build-muse/log.txt | sort -u | head -30; echo "Bouwen mislukt (build-muse/log.txt)."; exit 1; }
echo "Klaar: $(pwd)/build-muse/Build/Products/Debug/Melo.app"
