#!/bin/sh
# Toets OpenUI in Melo (2 dec 2026): de parser van OpenUI Lang, de catalogus met kaarten, het antwoord in delen en als platte
# tekst, de prompt, de acties en de tien vaste voorbeelden in openui-voorbeelden/ (toets-openui.swift). Zonder SwiftUI.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Zelfde script op de iPhone (App/, Gedeeld/) en de Mac (hoofdmap).
# Geen netwerk, geen echte gegevens, zonder venster. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>,
# langer met WILLEKEUR_AANTAL=<n>. De tekening zit in toets-openui-beeld.sh.
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; G=Gedeeld/; else P=; G=; fi
uit="${TMPDIR:-/tmp}/melo-toets-openui"
swiftc -parse-as-library -target arm64-apple-macos26.0 toets-openui.swift Willekeur.swift \
  ${P}OpenUILang.swift ${P}MeloUICatalogus.swift ${P}Streepjes.swift ${P}MeloUIAntwoord.swift ${P}MeloUIPrompt.swift \
  ${P}Antwoordvorm.swift ${G}Talen.swift -o "$uit"
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
