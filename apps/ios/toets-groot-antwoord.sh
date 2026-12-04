#!/bin/sh
# Grote gegenereerde toets van AppAntwoord.zelf en de somkaart (geld, datums, tijdzones, oplichting), 5 nov 2026.
# SIM=<udid> sh toets-groot-antwoord.sh   Uitslag: harnas/uitslagen/groot-antwoord.txt
set -e
cd "$(dirname "$0")"
mkdir -p build/toets harnas/uitslagen
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  toets-groot-antwoord.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TreinRit.swift Gedeeld/Betaaldag.swift App/Ruimte.swift Gedeeld/SoepelLezen.swift App/Opslag.swift App/AppAntwoord.swift Gedeeld/Oplichting.swift App/Vertaal.swift App/Lessen.swift Gedeeld/Beweging.swift App/Vorm.swift Gedeeld/HerinnerGesprek.swift Gedeeld/Voorvraag.swift App/Bestaand.swift App/Plannen.swift Gedeeld/AgendaKiezer.swift Gedeeld/BronZin.swift Gedeeld/Herkomst.swift App/Proef.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/Vondsten.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/KaartTaal.swift Gedeeld/MeloGezicht.swift Gedeeld/Kennis.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Beeld.swift Gedeeld/Rekenen.swift Gedeeld/Betalen.swift Gedeeld/Tekstgrootte.swift Gedeeld/Bronsteun.swift Gedeeld/Hulplijn.swift Gedeeld/Keurder.swift -o build/toets/toets-groot-antwoord
SIMCTL_CHILD_MELO_TALEN="$(pwd)/Talen" xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-groot-antwoord" -AppleLanguages "(${TAAL:-nl})" > harnas/uitslagen/groot-antwoord.txt 2>&1 || true
sed -n '/==== TABEL ====/,$p' harnas/uitslagen/groot-antwoord.txt
