#!/bin/sh
# Toetst Melo ín de App Sandbox: zelfde code, handtekening en container als Melo.app (eu.kamelo.melo), plus Zelftoets.swift.
# Leest je eigen Over jou alleen om te zien of hij opent; toont of verandert niets. Duurt ~1 minuut.
set -e
cd "$(dirname "$0")"
node "${KAMELO_EXT:-$HOME/KAMELO}/tools/pack.mjs" --safari --out safari-extensie > /dev/null
xcodegen generate -q
APP=build/zelftoets/Build/Products/Release/Melo.app
rm -rf "$APP"; mkdir -p build/zelftoets   # nooit een oude build toetsen (22 okt)
xcodebuild -project Melo.xcodeproj -scheme Melo -configuration Release -derivedDataPath build/zelftoets \
  -allowProvisioningUpdates OTHER_SWIFT_FLAGS='$(inherited) -D ZELFTOETS' \
  build > build/zelftoets/log.txt 2>&1 || { grep -E "error:" build/zelftoets/log.txt | head -20; echo "Bouwen mislukt."; exit 1; }
[ -x "$APP/Contents/MacOS/Melo" ] || { echo "Bouwen mislukt."; exit 1; }
"$APP/Contents/MacOS/Melo"
