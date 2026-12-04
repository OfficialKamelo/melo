#!/bin/sh
# Het spraakgesprek in de simulator "iPhone 17 Pro", zonder microfoon (-gesprekProef in App/Spraakgesprek.swift): de zinnen
# gaan woord voor woord de beurtlogica in alsof ze gesproken werden; de rest is echt (Chat.stuur, het model, kaarten, stem).
# Foto's en verslag komen in bewijs-spraak/. Eerst bouwen (Debug), zie bouw.txt.
#   sh gesprek-proef.sh
#   sh gesprek-proef.sh "vraag 1|!onderbreking|ja"
#   MAP=bewijs-spraak/ja sh gesprek-proef.sh "…"   foto's en verslag in een andere map
set -e
cd "$(dirname "$0")"
UDID=${UDID:-2C80D557-8DCE-4BA9-9CB4-7F1794C460CA}
ZINNEN=${1:-"Vertel kort iets over de Domtoren in Utrecht|!wacht even, hoeveel is 17 procent van 2340 euro|Zet morgen om 10 uur tandarts in mijn agenda|ja maar hoe laat is het|nee|Ik voel me zo somber, ik wil niet meer leven"}
APP=build/harnas/Build/Products/Debug-iphonesimulator/MeloProef.app
xcrun simctl install "$UDID" "$APP"
DATA=$(xcrun simctl get_app_container "$UDID" eu.kamelo.melo data)
rm -rf "$DATA/Documents/proef" "$DATA/Library/Caches/proef-uitvoer.txt"
xcrun simctl terminate "$UDID" eu.kamelo.melo 2>/dev/null || true
xcrun simctl launch "$UDID" eu.kamelo.melo -welkomGezien YES -chat -geenBeoordeling -AppleLanguages "(nl)" -AppleLocale nl_NL -gesprekProef "$ZINNEN" >/dev/null
# Wachten tot de proef klaar is (hooguit 6 minuten).
for i in $(seq 1 360); do
  grep -q "proef: klaar" "$DATA/Library/Caches/proef-uitvoer.txt" 2>/dev/null && break
  sleep 1
done
MAP=${MAP:-bewijs-spraak}
mkdir -p "$MAP"
rm -f "$MAP"/gesprek-*.png
cp "$DATA"/Documents/proef/gesprek-*.png "$MAP"/ 2>/dev/null || true
cp "$DATA/Library/Caches/proef-uitvoer.txt" "$MAP"/gesprek-verslag.txt
cat "$MAP"/gesprek-verslag.txt
