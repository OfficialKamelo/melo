#!/bin/sh
# Toets: wat Melo doet, als stappen (2 dec 2026; toets-melostappen.swift): de stappenbron MeloStappen, het verslag, het
# redeneerveld (KluisAntwoord.lees, EigenServer.leesKeuze) en .opnieuw bij een stille herkansing. Aparte toetsschrijver
# (docs/testen/TOETS-EERST.md). Zelfde script op de iPhone (App/ en Gedeeld/) en de Mac (hoofdmap). Draait in nl (de vaste
# zinnen) en en. Geen netwerk, geen echte pauzes, geen echte gegevens, zonder venster.
# Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; G=Gedeeld/; else P=; G=; fi
mkdir -p .toets
# Streepjes.swift alleen als het bestaat (op de Mac nog niet).
S=; for f in ${P}Streepjes.swift ${G}Streepjes.swift; do if [ -f "$f" ]; then case " $S " in *" $f "*) ;; *) S="$S $f" ;; esac; fi; done   # op de Mac zijn P en G leeg: niet twee keer
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-melostappen.swift Willekeur.swift ${P}MeloStappen.swift $S \
  ${P}AltijdKluis.swift ${P}Antwoordvorm.swift ${P}Denkplek.swift ${P}DenkplekMelder.swift ${P}EigenServer.swift \
  ${G}Talen.swift -o .toets/toets-melostappen
uitslag=0
for t in nl en; do
  echo "== taal $t"
  TOETS_TAAL=$t MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-melostappen -AppleLanguages "($t)" || uitslag=1
done
exit $uitslag
