#!/bin/sh
# Toetst welke stem voorleest (Stem.bron): Apple Premium/Verbeterd, dan Supertonic, dan compact; eigen keuze gaat voor.
#   sh toets-stemkeuze.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-stemkeuze.swift Gedeeld/Stem.swift Gedeeld/Voorlezen.swift Gedeeld/Talen.swift Gedeeld/Modelgrens.swift -o build/toets/toets-stemkeuze
./build/toets/toets-stemkeuze
