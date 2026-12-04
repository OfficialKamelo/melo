#!/bin/sh
# Meet hoe goed Melo voor iPhone afbeeldingen leest, met de AI van Apple op deze Mac (zelfde model als de iPhone).
# Toetsset gelijk aan melo-mac (beeldtoets/). Uitslag in beeldtoets/uitslag.txt. Duurt een paar minuten.
#   sh meet-beelden.sh [--keer N] [--alleen 01-som,07-melo-scherm]
set -e
cd "$(dirname "$0")"
mkdir -p build/beeldtoets
swift beeldtoets/maak.swift build/beeldtoets/beelden > /dev/null
swiftc -O -parse-as-library -target arm64-apple-macos26.0 beeldtoets/meet.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Hulplijn.swift Gedeeld/Modelgrens.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift \
  -o build/beeldtoets/meet
./build/beeldtoets/meet build/beeldtoets/beelden "$@"
