#!/bin/sh
# Toetst de reparaties uit de review van 29 okt op deze Mac (maakIets, zonderAanwijzingen, Rekenen.aanwijzing). Een paar seconden.
#   sh toets-review.sh            TAAL=en sh toets-review.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-review.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Hulplijn.swift -o build/toets/toets-review
MELO_TALEN="$(pwd)/Talen" ./build/toets/toets-review -AppleLanguages "(${TAAL:-nl})"
