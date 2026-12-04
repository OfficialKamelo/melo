#!/bin/sh
# Toetst Jouw regels en de poort (JouwRegels.swift, Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift, 15 nov 2026): herkennen in jouw vraag,
# status en geschiedenis, regels tegen handelingen, de tik, proef = nep, geheimen. Zonder netwerk, scherm of Sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-regels.swift JouwRegels.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift Talen.swift Keurder.swift Buitenschoon.swift Geheimfilter.swift -o .toets/toets-regels
MELO_TOETS=1 TZ=Europe/Amsterdam ./.toets/toets-regels -AppleLanguages "(nl)"
