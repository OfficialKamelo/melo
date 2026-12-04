#!/bin/sh
# Toetst Gedeeld/Oplichting.swift op de Mac zelf (geen simulator, licht): sh toets-oplichting.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun swiftc -O -parse-as-library toets-oplichting.swift Gedeeld/Oplichting.swift Gedeeld/Talen.swift -o build/toets/toets-oplichting
build/toets/toets-oplichting
