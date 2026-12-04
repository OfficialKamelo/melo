#!/bin/sh
# Snelheid van Melo op deze Mac (toets-snelheid.swift): eerste woord, heel antwoord, opschonen. Faalt boven de grens.
# Een halve minuut tot een minuut. Draai hem niet naast een render of een andere modeltoets: dan meet je de drukte.
#   sh toets-snelheid.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-snelheid.swift Gedeeld/Opschonen.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Hulplijn.swift -o build/toets/toets-snelheid
./build/toets/toets-snelheid -AppleLanguages "(nl)"
