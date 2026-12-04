#!/bin/sh
# Toetst welke stem voorleest (Stem.bron): Apple Premium/Verbeterd, dan Supertonic, dan compact; eigen keuze gaat voor.
#   sh toets-stemkeuze.sh
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library toets-stemkeuze.swift Stem.swift Voorlezen.swift Talen.swift -o .toets/toets-stemkeuze
./.toets/toets-stemkeuze
