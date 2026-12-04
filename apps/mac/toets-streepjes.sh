#!/bin/sh
# Toets: geen gedachtestreepjes (— en –) in Melo's antwoorden (2 dec 2026; toets-streepjes.swift). Aparte toetsschrijver
# (docs/testen/TOETS-EERST.md). Zelfde script op de iPhone (App/, Gedeeld/) en de Mac (hoofdmap). Drie bouwsels uit één bestand:
#   1. Streepjes.schoon (alleen Streepjes.swift): twintig vaste zinnen, randgevallen, willekeurige invoer
#   2. AltijdKluis.systeem in nl en en, en Antwoordvorm.instructies (zoals toets-kluissysteem.sh, plus Streepjes.swift)
#   3. MeloUIPrompt.openui, MeloUICatalogus.schoon en MeloUIAntwoord.lees (zoals toets-openui.sh, plus Streepjes.swift)
# Geen netwerk, geen echte gegevens, zonder venster. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>,
# langer met WILLEKEUR_AANTAL=<n>.
cd "$(dirname "$0")" || exit 1
if [ -f App/AltijdKluis.swift ]; then P=App/; G=Gedeeld/; else P=; G=; fi
mkdir -p .toets
S="swiftc -parse-as-library -target arm64-apple-macos26.0"
uitslag=0

echo "== 1. Streepjes.schoon"
if $S toets-streepjes.swift Willekeur.swift ${P}Streepjes.swift -o .toets/toets-streepjes; then
  MELO_ZONDER_VENSTER=1 ./.toets/toets-streepjes || uitslag=1
else echo "  ✗ bouwt niet"; uitslag=1; fi

echo "== 2. prompt van de chat"
if $S -D STREEPJES_KLUIS toets-streepjes.swift Willekeur.swift ${P}Streepjes.swift ${P}AltijdKluis.swift ${P}Antwoordvorm.swift \
  ${P}Denkplek.swift ${P}DenkplekMelder.swift ${P}EigenServer.swift ${P}MeloStappen.swift ${G}MeloRegio.swift ${G}Talen.swift \
  -o .toets/toets-streepjes-kluis; then
  for t in nl en; do
    echo "== taal $t"
    TOETS_TAAL=$t MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-streepjes-kluis -AppleLanguages "($t)" || uitslag=1
  done
else echo "  ✗ bouwt niet"; uitslag=1; fi

echo "== 3. OpenUI"
if $S -D STREEPJES_OPENUI toets-streepjes.swift Willekeur.swift ${P}Streepjes.swift ${P}OpenUILang.swift ${P}MeloUICatalogus.swift \
  ${P}MeloUIAntwoord.swift ${P}MeloUIPrompt.swift ${P}Antwoordvorm.swift ${G}Talen.swift -o .toets/toets-streepjes-openui; then
  MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-streepjes-openui -AppleLanguages "(nl)" || uitslag=1
else echo "  ✗ bouwt niet"; uitslag=1; fi

[ $uitslag = 0 ] && echo "\ntoets-streepjes: alles groen" || echo "\ntoets-streepjes: ROOD"
exit $uitslag
