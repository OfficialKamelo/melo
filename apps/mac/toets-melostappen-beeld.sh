#!/bin/sh
# Beeldtoets wat Melo doet (2 dec 2026): tekent MeloStappenRegel en MeloStappenKlaar (MeloStappenVlak.swift) op breedte 390
# en 700, licht en donker, zonder venster en zonder simulator (toets-melostappen-beeld.swift). De PNG's gaan naar
# $MELO_MOMENT_MAP (standaard ${TMPDIR:-/tmp}/melo-stappen-beeld); de paden staan in de uitvoer.
#   sh toets-melostappen-beeld.sh        MELO_MOMENT_MAP=bewijs-stappen sh toets-melostappen-beeld.sh
# Zelfde script op de iPhone (App/, Gedeeld/) en de Mac (hoofdmap). Geen netwerk, verzonnen gegevens.
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then P=App/; G=Gedeeld/; else P=; G=; fi
uit="${TMPDIR:-/tmp}/melo-toets-melostappen-beeld"
MELO_MOMENT_MAP="${MELO_MOMENT_MAP:-${TMPDIR:-/tmp}/melo-stappen-beeld}"
export MELO_MOMENT_MAP
mkdir -p "$MELO_MOMENT_MAP"
# Streepjes.swift alleen als het bestaat (op de Mac nog niet).
S=; for f in ${P}Streepjes.swift ${G}Streepjes.swift; do if [ -f "$f" ]; then case " $S " in *" $f "*) ;; *) S="$S $f" ;; esac; fi; done   # op de Mac zijn P en G leeg: niet twee keer
swiftc -parse-as-library -target arm64-apple-macos26.0 toets-melostappen-beeld.swift \
  ${P}MeloStappenVlak.swift ${P}MeloStappen.swift $S ${P}MeloKleur.swift ${P}Ruimte.swift ${G}Beweging.swift ${G}Talen.swift -o "$uit"
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
