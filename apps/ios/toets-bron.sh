#!/bin/sh
# Toetst de bronroute zonder model en zonder netwerk (Gedeeld/Bronsteun.swift): onderwerp, terugvragen, passages, nakijken,
# data en verzonnen bijlagen. Duurt een paar seconden. sh toets-bron.sh [pad/naar/set.json]
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-bron.swift Gedeeld/Beweging.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Hulplijn.swift -o build/toets/toets-bron 2>&1 | grep -E "error" || true
./build/toets/toets-bron "${1:-../../docs/testen/evaluatie-8nov/set.json}"
