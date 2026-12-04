#!/bin/sh
# Bouwt Melo.app: gesandboxt en ondertekend met het team van Kamelo (XXXXXXXXXX), zoals in de Mac App Store (17 okt 2026).
# Xcode maakt het ontwikkelprofiel zelf (Xcode → Settings → Accounts moet ingelogd zijn). Voor de App Store: winkel.sh.
set -e
cd "$(dirname "$0")"
# De Melo-extensie voor Safari (gaat mee in Melo.app, MeloSafari): uit ~/KAMELO, of uit KAMELO_EXT (een werkkopie met een branch).
node "${KAMELO_EXT:-$HOME/KAMELO}/tools/pack.mjs" --safari --out safari-extensie > /dev/null
xcodegen generate -q
# Eerst de oude build weg en op de uitkomst van xcodebuild letten: anders gaf een mislukte build de vorige Melo.app (22 okt).
rm -rf build/Build/Products/Release/Melo.app
mkdir -p build
xcodebuild -project Melo.xcodeproj -scheme Melo -configuration Release -derivedDataPath build \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration build > build/log.txt 2>&1 \
  || { grep -E "error:" build/log.txt | head -20; echo "Bouwen mislukt (volledig log: build/log.txt)."; exit 1; }
[ -d build/Build/Products/Release/Melo.app ] || { echo "Bouwen mislukt (zie build/log.txt)."; exit 1; }
rm -rf Melo.app && ditto build/Build/Products/Release/Melo.app Melo.app
codesign --verify --strict Melo.app
echo "Klaar: $(pwd)/Melo.app ($(plutil -extract CFBundleShortVersionString raw Melo.app/Contents/Info.plist), gesandboxt, team XXXXXXXXXX)"
