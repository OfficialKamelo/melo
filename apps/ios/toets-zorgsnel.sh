#!/bin/sh
# Toets: de zorgcheck snel op lange tekst, met precies dezelfde uitkomst als de oude firstMatch (2 dec 2026; toets-zorgsnel.swift,
# gelijk aan melo-mac). Snelvangnet en MeloRegels.crisis / zorgNodig (Gedeeld/MeloGesprek.swift), tegen vangnet.json. Op de Mac,
# -O, zonder simulator, netwerk of model. Een paar minuten. WILLEKEUR_ZAAD=<zaad> herhaalt. Exit ≠ 0 bij een fout of als hij niet bouwt.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -D MELO_IPHONE -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-zorgsnel.swift Willekeur.swift Gedeeld/Invoerrust.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Hulplijn.swift Gedeeld/Modelgrens.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift -o build/toets/toets-zorgsnel
TZ=Europe/Amsterdam ./build/toets/toets-zorgsnel -AppleLanguages "(nl)"
