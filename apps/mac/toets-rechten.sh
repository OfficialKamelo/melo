#!/bin/sh
# Toetst de rechten per koppeling (Poort.swift, Rechten): standaard aan, uit = de poort zegt nee, ook met een tik.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-rechten.swift JouwRegels.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift Talen.swift -o .toets/toets-rechten
./.toets/toets-rechten -AppleLanguages "(nl)"
