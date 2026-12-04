#!/bin/sh
# Toets 112 (17 nov 2026): beroerte en pijn op de borst → altijd eerst Bel nu 112, in code. sh toets-112.sh


set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-112.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Hulplijn.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Notitie.swift -o build/toets/toets-112
MELO_TALEN="$(pwd)/Talen" ./build/toets/toets-112 -AppleLanguages "(${TAAL:-nl})"
