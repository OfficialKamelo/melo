#!/bin/sh
# Beeldtoets OpenUI in Melo (2 dec 2026): tekent de tien voorbeelden uit openui-voorbeelden/ met MeloUIVlak, breedte 390 en
# 700, licht en donker, zonder venster en zonder simulator (toets-openui-beeld.swift). De PNG's gaan naar $MELO_MOMENT_MAP
# (standaard ${TMPDIR:-/tmp}/melo-openui-beeld); de paden staan in de uitvoer.
#   sh toets-openui-beeld.sh        MELO_MOMENT_MAP=bewijs-openui sh toets-openui-beeld.sh
# Zelfde script op de iPhone (App/, Gedeeld/) en de Mac (hoofdmap). Geen netwerk, geen echte gegevens.
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; G=Gedeeld/; else P=; G=; fi
uit="${TMPDIR:-/tmp}/melo-toets-openui-beeld"
MELO_MOMENT_MAP="${MELO_MOMENT_MAP:-${TMPDIR:-/tmp}/melo-openui-beeld}"
export MELO_MOMENT_MAP
mkdir -p "$MELO_MOMENT_MAP"
swiftc -parse-as-library -target arm64-apple-macos26.0 toets-openui-beeld.swift \
  ${P}OpenUILang.swift ${P}MeloUICatalogus.swift ${P}Streepjes.swift ${P}MeloUIAntwoord.swift ${P}MeloUIPrompt.swift ${P}MeloUIVlak.swift \
  ${P}Antwoordvorm.swift ${P}MeloKleur.swift ${P}Ruimte.swift ${G}Beweging.swift ${G}Talen.swift -o "$uit"
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
