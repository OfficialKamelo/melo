#!/bin/sh
# Toets: Melo noemt nooit een modelnaam (2 dec 2026: "nooit DeepSeek benoemen"; toets-geenmodelnaam.swift). Aparte
# toetsschrijver (docs/testen/TOETS-EERST.md). Zelfde script op de iPhone (App/ en Gedeeld/) en de Mac (hoofdmap, zonder
# toets-*.swift). Zoekt in de string-literals van de bronnen (niet in commentaar) en toetst de echte teksten in nl en en.
# Geen netwerk, geen echte gegevens, zonder venster. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; G=Gedeeld/; else P=; G=; fi
mkdir -p .toets
lijst="$(pwd)/.toets/geenmodelnaam-bronnen.txt"
if [ -n "$P" ]; then
  # Widget/ sinds 3 dec: de teksten van het Dynamic Island van Vraag Melo (VraagEiland.swift, VraagLiveActivity.swift).
  find App Gedeeld Widget -name '*.swift' | sort > "$lijst"
else
  ls *.swift | grep -v '^toets-' | sort > "$lijst"
fi
# Bestanden die er niet altijd zijn: MeloStappen.swift (Denkplek.swift gebruikt het na opdracht B) en Streepjes.swift (de
# OpenUI-bestanden en MeloStappen gebruiken het; op de Mac nog niet). Alleen meenemen als ze bestaan.
S=; for f in ${P}MeloStappen.swift ${P}Streepjes.swift ${G}Streepjes.swift; do if [ -f "$f" ]; then case " $S " in *" $f "*) ;; *) S="$S $f" ;; esac; fi; done   # op de Mac zijn P en G leeg: niet twee keer
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-geenmodelnaam.swift Willekeur.swift \
  ${P}AltijdKluis.swift ${P}Antwoordvorm.swift ${P}Denkplek.swift ${P}DenkplekMelder.swift ${P}EigenServer.swift $S \
  ${P}OpenUILang.swift ${P}MeloUICatalogus.swift ${P}MeloUIAntwoord.swift ${P}MeloUIPrompt.swift \
  ${G}Talen.swift -o .toets/toets-geenmodelnaam
uitslag=0
for t in nl en; do
  echo "== taal $t"
  # De bronnen één keer (in nl); de teksten in elke taal.
  if [ $t = nl ]; then gb=; else gb=1; fi
  BRONNEN_LIJST="$lijst" GEEN_BRONNEN=$gb TOETS_TAAL=$t MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" \
    ./.toets/toets-geenmodelnaam -AppleLanguages "($t)" || uitslag=1
done
exit $uitslag
