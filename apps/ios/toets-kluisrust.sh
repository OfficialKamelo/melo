#!/bin/sh
# Toets: Melo Cloud altijd DeepSeek en geen kapotte verbinding (2 dec 2026, toets-kluisrust.swift). Aparte toetsschrijver
# (docs/testen/TOETS-EERST.md). Zelfde script op de Mac (hoofdmap) en de iPhone (App/ en Gedeeld/).
# Geen netwerk, geen echte pauzes, geen echte gegevens, zonder venster. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; T=Gedeeld/Talen.swift; else P=; T=Talen.swift; fi
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluisrust.swift Willekeur.swift ${P}AltijdKluis.swift ${P}Antwoordvorm.swift ${P}Denkplek.swift ${P}DenkplekMelder.swift ${P}EigenServer.swift ${P}MeloStappen.swift ${P}Streepjes.swift $T -o .toets/toets-kluisrust
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-kluisrust -AppleLanguages "(nl)"
