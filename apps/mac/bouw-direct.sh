#!/bin/sh
# Bouwt Melo.app voor kamelo.eu (23 okt 2026): zonder zandbak, met meelezen (MELO_DIRECT, Meelezen.swift), hardened runtime.
# Nu ondertekend met het ontwikkelcertificaat (alleen op deze Mac te proberen); voor verspreiden: Developer ID + notarisatie
# (komt in winkel-direct.sh zodra het certificaat er is). Uitvoer: build-direct/Melo.app.
set -e
cd "$(dirname "$0")"
# De NSFW-classifier van het eigen beeldmodel (EigenBeeld.swift) moet erin: zonder toont Melo geen eigen plaatjes.
[ -d Modellen/NSFW.mlpackage ] || { echo "Modellen/NSFW.mlpackage ontbreekt: draai eerst sh zet-nsfw-om.sh"; exit 1; }
node "${KAMELO_EXT:-$HOME/KAMELO}/tools/pack.mjs" --safari --out safari-extensie > /dev/null
xcodegen generate -q --spec project-direct.yml
mkdir -p build-direct
xcodebuild -project Melo.xcodeproj -scheme Melo -configuration Release -derivedDataPath build-direct/dd \
  -allowProvisioningUpdates -skipMacroValidation ${BOUW:+CURRENT_PROJECT_VERSION="$BOUW"} \
  build > build-direct/log.txt 2>&1 \
  || { grep -E "error:" build-direct/log.txt | head -20; echo "Bouwen mislukt (build-direct/log.txt)."; exit 1; }
rm -rf build-direct/Melo.app && ditto build-direct/dd/Build/Products/Release/Melo.app build-direct/Melo.app
codesign --verify --strict build-direct/Melo.app
codesign -d --entitlements - build-direct/Melo.app 2>/dev/null | grep -q app-sandbox && { echo "Fout: de kamelo.eu-versie heeft toch een zandbak."; exit 1; }
echo "Klaar: $(pwd)/build-direct/Melo.app (zonder zandbak, met meelezen)"
