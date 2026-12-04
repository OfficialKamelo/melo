#!/bin/sh
# De waakhond en de tijdslimieten: Melo blijft nooit eindeloos hangen (13 nov, toets-waakhond.swift). Op deze Mac, zonder
# model, simulator of scherm. Ongeveer een halve minuut.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -D MELO_TOETS -parse-as-library -target arm64-apple-macos26.0 toets-waakhond.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Notitie.swift Gedeeld/Hulplijn.swift -o build/toets/toets-waakhond
MELO_TALEN="$(pwd)/Talen" ./build/toets/toets-waakhond -AppleLanguages "(${TAAL:-nl})"
