#!/bin/sh
# Toets: elke AI-klus volgt de keuze uit de onboarding (2 dec 2026, toets-klusroute.swift en toets-klusplekken.sh).
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Zelfde script op de Mac (hoofdmap) en de iPhone (App/ en Gedeeld/).
# Geen netwerk, geen echte gegevens, zonder venster. Willekeurige invoer: het zaad staat in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; T=Gedeeld/Talen.swift; else P=; T=Talen.swift; fi
fout=0
echo "Plekken"
sh ./toets-klusplekken.sh || fout=1
mkdir -p .toets
if swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-klusroute.swift Willekeur.swift ${P}AltijdKluis.swift ${P}Antwoordvorm.swift ${P}Denkplek.swift ${P}DenkplekMelder.swift ${P}EigenServer.swift ${P}MeloStappen.swift ${P}Streepjes.swift $T -o .toets/toets-klusroute; then
  MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-klusroute -AppleLanguages "(nl)" || fout=1
else
  echo "✗ toets-klusroute bouwt niet"; fout=1
fi
exit $fout
