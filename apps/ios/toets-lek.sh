#!/bin/sh
# Toetst het lekfilter van Melo voor iPhone op deze Mac (MeloRegels.lekt, Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/Router.swift). Een paar seconden. Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Hulplijn.swift
#   sh toets-lek.sh            TAAL=en sh toets-lek.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-lek.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Notitie.swift Gedeeld/Hulplijn.swift -o build/toets/toets-lek
MELO_TALEN="$(pwd)/Talen" ./build/toets/toets-lek -AppleLanguages "(${TAAL:-nl})"
