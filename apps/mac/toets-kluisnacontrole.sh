#!/bin/sh
# Oude nacontroles niet over antwoorden van Melo Cloud of je eigen AI (2 dec 2026, punt 1; toets-kluisnacontrole.swift).
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Bouwt met alle app-bestanden (toets-lijst.sh) en -D TOETS, zoals
# toets-rapport.sh, plus Willekeur.swift. Geen model, geen netwerk, zonder venster.
# Willekeurige invoer: het zaad staat in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-kluisnacontrole.swift $(sh toets-lijst.sh Willekeur.swift) -o .toets/toets-kluisnacontrole
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-kluisnacontrole -AppleLanguages "(nl)"
