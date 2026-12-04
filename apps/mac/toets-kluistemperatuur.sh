#!/bin/sh
# Toets: temperatuur 0,6 voor gewone chat, 0 voor de takenmotor en de kleine klussen (2 dec 2026, punt 3;
# toets-kluistemperatuur.swift). Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Zelfde script op de Mac (hoofdmap) en de
# iPhone (App/ en Gedeeld/). KluisLijnTinfoil.swift en App.swift: broncontrole, ook tegen de andere map (ANDERE_MAP=<pad>, anders
# de buurmap melo-mac-samen*/melo-ios-samen* met het hoogste nummer).
# Geen netwerk, geen echte gegevens, zonder venster. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; T=Gedeeld/Talen.swift; else P=; T=Talen.swift; fi
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluistemperatuur.swift Willekeur.swift ${P}AltijdKluis.swift ${P}Antwoordvorm.swift ${P}Denkplek.swift ${P}DenkplekMelder.swift ${P}EigenServer.swift ${P}MeloStappen.swift ${P}Streepjes.swift $T -o .toets/toets-kluistemperatuur
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-kluistemperatuur -AppleLanguages "(nl)"
