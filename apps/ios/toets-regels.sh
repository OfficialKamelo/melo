#!/bin/sh
# Toetst Jouw regels en de poort (Gedeeld/JouwRegels.swift, Gedeeld/Poort.swift Gedeeld/Startpoort.swift, 15 nov 2026): herkennen in jouw vraag,
# status en geschiedenis, regels tegen handelingen, de tik, proef = nep, geheimen. Zonder netwerk, scherm of Sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-regels.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/JouwRegels.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/Talen.swift Gedeeld/Keurder.swift -o .toets/toets-regels
MELO_TOETS=1 TZ=Europe/Amsterdam ./.toets/toets-regels -AppleLanguages "(nl)"
