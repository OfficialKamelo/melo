#!/bin/sh
# Toets: de systeemprompt van Melo Cloud weet de dag, de tijd, de tijdzone en het land, en is eerlijk (2 dec 2026, punt 2;
# toets-kluissysteem.swift). Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Zelfde script op de Mac (hoofdmap) en de
# iPhone (App/ en Gedeeld/). Draait in vijf talen (nl en en met de vaste zinnen; de, fr, es alleen de datum en het land).
# Geen netwerk, geen echte gegevens, zonder venster. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; G=Gedeeld/; else P=; G=; fi
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluissysteem.swift Willekeur.swift ${P}AltijdKluis.swift ${P}Antwoordvorm.swift ${P}Denkplek.swift ${P}DenkplekMelder.swift ${P}EigenServer.swift ${P}MeloStappen.swift ${P}Streepjes.swift ${G}MeloRegio.swift ${G}Talen.swift -o .toets/toets-kluissysteem
uitslag=0
for t in nl en de fr es; do
  echo "== taal $t"
  TOETS_TAAL=$t MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-kluissysteem -AppleLanguages "($t)" || uitslag=1
done
exit $uitslag
