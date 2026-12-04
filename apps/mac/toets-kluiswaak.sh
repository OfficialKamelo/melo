#!/bin/sh
# Toets punt 4 en 5 (2 dec 2026): met Melo Cloud of je eigen AI geen zin over "de AI op deze Mac" (toets-kluiswaak.swift) en geen
# model op deze Mac voorverwarmen of laden (toets-kluislaad.swift). Aparte toetsschrijver (docs/testen/TOETS-EERST.md).
# Met de echte Chat via toets-lijst.sh en -D TOETS. Geen model, geen netwerk, geen echte gegevens, zonder venster.
# Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>. Alleen punt 4: sh toets-kluiswaak.sh 4; alleen punt 5: sh toets-kluiswaak.sh 5.
cd "$(dirname "$0")"
mkdir -p .toets
W="${1:-45}"
uit=0
if echo "$W" | grep -q 4; then
  echo "== Punt 4: vastZin =="
  if swiftc -D TOETS -O -D MELO_TOETS -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-kluiswaak.swift Willekeur.swift $(sh toets-lijst.sh) -o .toets/toets-kluiswaak; then
    for taal in nl en; do MELO_ZONDER_VENSTER=1 ./.toets/toets-kluiswaak -AppleLanguages "($taal)" || uit=1; done
  else echo "✗ punt 4 bouwt niet"; uit=1; fi
fi
if echo "$W" | grep -q 5; then
  echo "== Punt 5: niet lokaal laden =="
  if swiftc -D TOETS -O -D MELO_TOETS -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-kluislaad.swift Willekeur.swift $(sh toets-lijst.sh) -o .toets/toets-kluislaad; then
    MELO_ZONDER_VENSTER=1 ./.toets/toets-kluislaad -AppleLanguages "(nl)" || uit=1
    MELO_ZONDER_VENSTER=1 ./.toets/toets-kluislaad -AppleLanguages "(en)" -denkplek toestel || uit=1
  else echo "✗ punt 5 bouwt niet"; uit=1; fi
fi
exit $uit
