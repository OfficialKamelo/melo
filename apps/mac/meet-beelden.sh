#!/bin/sh
# Meet hoe goed Melo afbeeldingen leest, met de echte AI van Apple op deze Mac (beeldtoets/: 20 afbeeldingen, vragen.json).
# Uitslag in beeldtoets/uitslag.txt (gaat mee in git: zo zie je per ronde of het beter werd). Duurt een paar minuten.
#   sh meet-beelden.sh [--keer N] [--alleen 01-som,07-melo-scherm]
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swift beeldtoets/maak.swift .toets/beelden > /dev/null
# Alle bronbestanden van Melo.app (zoals voorbeeld.sh; de vaste lijst liep achter, 27 okt), met VOORBEELD zonder @main van de app.
BRONNEN=$(ls *.swift | grep -vE '^(toets.*|maak-.*|venster|Winkelfotos|Zelftoets|Updates|Voorbeeld)\.swift$')
swiftc -O -parse-as-library -D VOORBEELD -target arm64-apple-macos26.0 beeldtoets/meet.swift $BRONNEN -o .toets/meet-beelden
./.toets/meet-beelden .toets/beelden "$@"
